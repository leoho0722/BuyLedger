package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.SecretText
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockEngineConfig
import io.ktor.client.engine.mock.MockRequestHandleScope
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.currentCoroutineContext
import kotlin.coroutines.ContinuationInterceptor

/** 測試使用的主機名稱 */
internal const val TEST_HOST = "backend.example.invalid"

/**
 * 依序交回準備好的 token 結果的替身，並記下每次要求的種類
 *
 * @property results 依序交回的結果
 */
internal class MockAppCheckTokens(
    private vararg val results: AppCheckTokenResult = arrayOf(issued("test-token"), issued("renewed-token")),
) : AppCheckTokenSource {

    /** 每次要求的種類，依要求的順序 */
    val requests = mutableListOf<AppCheckTokenKind>()

    /**
     * 記下要求並交回下一個結果
     *
     * @param kind 要取得哪一種
     * @return 這一次準備的結果；多出來的要求拿不到 token，由 [requests] 看得出多要了幾次
     */
    override suspend fun token(kind: AppCheckTokenKind): AppCheckTokenResult {
        requests += kind
        return results.getOrElse(requests.lastIndex) { AppCheckTokenResult.Refused }
    }

    /** 建立結果 */
    companion object {

        /**
         * 取得 token 的結果
         *
         * @param token token 的內容
         * @return 帶有 [token] 的結果
         */
        fun issued(token: String): AppCheckTokenResult = AppCheckTokenResult.Issued(SecretText(token))
    }
}

/**
 * 建立在測試的虛擬時間執行的模擬後端
 *
 * engine 預設使用自己的執行緒，虛擬時間不會等它，請求的時限會立刻到期
 *
 * @param handler 對每個請求的回應
 * @return 記下每個請求的 engine
 */
internal suspend fun makeBackendEngine(
    handler: suspend MockRequestHandleScope.(HttpRequestData) -> HttpResponseData,
): MockEngine {
    val testDispatcher = currentCoroutineContext()[ContinuationInterceptor] as CoroutineDispatcher
    return MockEngine(
        MockEngineConfig().apply {
            dispatcher = testDispatcher
            addHandler(handler)
            // 同一個處理方式用在每個請求
            reuseHandlers = true
        },
    )
}

/**
 * 建立每次都回應相同內容的模擬後端
 *
 * @param body 回應內容
 * @param statusCode HTTP 狀態碼
 * @return 記下每個請求的 engine
 */
internal suspend fun makeBackendEngine(body: String, statusCode: Int = 200): MockEngine =
    makeBackendEngine { respond(body, HttpStatusCode.fromValue(statusCode)) }

/**
 * 建立連到模擬後端的用戶端
 *
 * @param engine 模擬後端
 * @param tokens 取得 token 的替身
 * @param host 後端的主機名稱
 * @param logWarning 記錄一則警告
 * @return 使用 [engine] 的用戶端
 */
internal fun makeBackendClient(
    engine: MockEngine,
    tokens: AppCheckTokenSource = MockAppCheckTokens(),
    host: String = TEST_HOST,
    logWarning: (String) -> Unit = {},
): BackendClient = BackendClient(engine, BackendUrls.forHost(host), tokens, logWarning)

/**
 * 讀出請求的內容
 *
 * @receiver 模擬後端收到的請求
 * @return 內容的文字；沒有內容時是空字串
 */
internal suspend fun HttpRequestData.bodyText(): String = body.toByteArray().decodeToString()
