package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.coremodel.callPlatform
import io.ktor.client.HttpClient
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.request.header
import io.ktor.client.request.request
import io.ktor.client.request.setBody
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.HttpMethod
import io.ktor.http.contentType
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.coroutines.cancellation.CancellationException
import kotlin.time.Duration.Companion.seconds

/**
 * 呼叫後端的結果
 *
 * @param T 取得成功的內容
 */
internal sealed interface BackendResult<out T> {

    /**
     * 取得成功
     *
     * @param T 內容的型別
     * @property value 讀出的內容
     */
    data class Success<out T>(val value: T) : BackendResult<T>

    /**
     * 取得失敗
     *
     * @property failure 失敗的類別
     */
    data class Failed(val failure: NetworkFailure) : BackendResult<Nothing>
}

/**
 * 後端或 API Gateway 的回應
 *
 * @property statusCode HTTP 狀態碼
 * @property body 回應內容的文字
 */
internal class BackendResponse(val statusCode: Int, val body: String) {

    /** 狀態碼是不是 2xx；API Gateway 自己產生的錯誤沒有契約的格式，所以先看狀態碼再看內容 */
    private val isSuccessful: Boolean
        get() = statusCode in 200..299

    /** 後端的錯誤代碼，可能是這個版本不認得的；狀態碼是 2xx 或內容不是後端的錯誤格式時為 `null` */
    val errorCode: String?
        get() = if (isSuccessful) null else BackendResponseDecoder.errorCode(body)

    /**
     * 由 2xx 的內容讀出值
     *
     * @param T 內容的型別
     * @param decode 由回應的文字讀出內容，讀不懂時回傳 `null`
     * @return 內容或失敗的類別
     */
    fun <T : Any> read(decode: (String) -> T?): BackendResult<T> {
        if (!isSuccessful) return BackendResult.Failed(NetworkFailure.Http(statusCode))
        return decode(body)?.let { BackendResult.Success(it) } ?: BackendResult.Failed(NetworkFailure.Decoding)
    }
}

/**
 * 呼叫 BuyLedger 後端的唯一出口：附上 App Check token、重試並把失敗分類
 *
 * 規則見 `shared/CLAUDE.md`「後端請求」，和 iOS 的同名型別通過同一份案例表
 *
 * @param httpEngine 送出請求的 engine，由呼叫端擁有，這裡不關閉
 * @property urls 後端的網址；主機沒有設定或不能使用時為 `null`，這時不送出請求
 * @property tokens 取得 App Check token 的能力
 * @property logWarning 記錄一則警告
 */
internal class BackendClient(
    httpEngine: HttpClientEngine,
    private val urls: BackendUrls?,
    private val tokens: AppCheckTokenSource,
    private val logWarning: (String) -> Unit,
) {

    /** 送出請求的用戶端；不跟隨轉址，標頭的 token 才不會送到其他主機 */
    private val httpClient = HttpClient(httpEngine) { followRedirects = false }

    /**
     * 呼叫一個路由並讀出內容
     *
     * @param T 內容的型別
     * @param route 要呼叫的路由
     * @param decode 由回應的文字讀出內容，讀不懂時回傳 `null`
     * @return 內容或失敗的類別
     * @throws CancellationException 呼叫端被取消時，之後也不會再送出請求
     */
    suspend fun <T : Any> load(route: BackendRoute, decode: (String) -> T?): BackendResult<T> =
        when (val answer = fetchResponse(route)) {
            is BackendResult.Failed -> answer
            is BackendResult.Success -> answer.value.read(decode)
        }

    /**
     * 送出請求；回應 401 時換新 token 再送一次，其他結果都不重試
     *
     * 只有要看錯誤代碼的路由直接使用，其他路由使用 [load]
     *
     * @param route 要呼叫的路由
     * @return 401 以外的回應或失敗的類別
     * @throws CancellationException 呼叫端被取消時，之後也不會再送出請求
     */
    suspend fun fetchResponse(route: BackendRoute): BackendResult<BackendResponse> {
        val url = urls?.url(route) ?: return BackendResult.Failed(NetworkFailure.Transport)
        val first = attempt(route, url, route.firstTokenKind)
        if (!first.isUnauthorized) return first
        // token 剛好過期或簽署的公鑰輪替時，換新就能通過
        val second = attempt(route, url, route.retryTokenKind)
        return if (second.isUnauthorized) BackendResult.Failed(NetworkFailure.AppVerificationFailed) else second
    }

    /**
     * 取得 token 並送出一次請求；拿不到 token 時不送出
     *
     * @param route 要呼叫的路由
     * @param url 完整的網址
     * @param tokenKind 要使用哪一種 token
     * @return 任何狀態碼的回應，或失敗的類別
     */
    private suspend fun attempt(
        route: BackendRoute,
        url: String,
        tokenKind: AppCheckTokenKind,
    ): BackendResult<BackendResponse> = when (val result = token(tokenKind)) {
        is AppCheckTokenResult.Issued -> send(route, url, result.token)
        AppCheckTokenResult.Unreachable -> BackendResult.Failed(NetworkFailure.Transport)
        AppCheckTokenResult.Refused -> BackendResult.Failed(NetworkFailure.AppVerificationFailed)
    }

    /**
     * 在時限內取得 token
     *
     * @param kind 要取得哪一種
     * @return token 或給不出的原因；超過時限時視為連不上，實作丟出錯誤時視為給不出
     */
    private suspend fun token(kind: AppCheckTokenKind): AppCheckTokenResult {
        val result = withTimeoutOrNull(timeLimit) {
            callPlatform<AppCheckTokenResult>(onFailure = { AppCheckTokenResult.Refused }) { tokens.token(kind) }
        }
        if (result != null) return result
        // 請求沒有送出，後端的紀錄查不到這次失敗
        logWarning("取得 App Check token 逾時")
        return AppCheckTokenResult.Unreachable
    }

    /**
     * 在時限內送出一次請求並讀完回應
     *
     * @param route 要呼叫的路由
     * @param url 完整的網址
     * @param token 放進標頭的 App Check token
     * @return 任何狀態碼的回應；連線失敗或超過時限時是傳輸失敗
     */
    private suspend fun send(
        route: BackendRoute,
        url: String,
        token: SecretText,
    ): BackendResult<BackendResponse> {
        // 取 token 期間畫面已經關閉時不再送出
        currentCoroutineContext().ensureActive()
        return withTimeoutOrNull(timeLimit) {
            // 不記錄例外：OkHttp 遇到不能放進標頭的字元時，訊息會引用 token
            callPlatform<BackendResult<BackendResponse>>(
                onFailure = { BackendResult.Failed(NetworkFailure.Transport) },
            ) {
                val response = httpClient.request(url) {
                    header("X-Firebase-AppCheck", token.reveal())
                    route.body?.let { body ->
                        method = HttpMethod.Post
                        contentType(ContentType.Application.Json)
                        setBody(body)
                    }
                }
                BackendResult.Success(BackendResponse(response.status.value, response.bodyAsText()))
            }
        } ?: BackendResult.Failed(NetworkFailure.Transport)
    }

    /** 後端或 API Gateway 沒有接受這次的 token */
    private val BackendResult<BackendResponse>.isUnauthorized: Boolean
        get() = this is BackendResult.Success && value.statusCode == 401

    /** 時間上限 */
    private companion object {

        /** 取得 token 與每個請求各自的時間上限 */
        val timeLimit = 15.seconds
    }
}
