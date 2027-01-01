package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.network.AppCheckTokenKind
import com.leoho.buyledger.shared.network.AppCheckTokenResult
import com.leoho.buyledger.shared.network.BackendResult
import com.leoho.buyledger.shared.network.BackendRoute
import com.leoho.buyledger.shared.network.MockAppCheckTokens
import com.leoho.buyledger.shared.network.makeBackendClient
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** 後端請求的案例表：每一列是取 token 的結果與後端的回應，結果是要求的 token、送出的次數與失敗的類別 */
// spectra-scenario: backend-client-access / The client of one platform treats an answer differently
// spectra-scenario: backend-client-access / The client of one platform treats an answer differently / attempts and results
// spectra-scenario: backend-client-access / App Check provides no token
// spectra-scenario: backend-client-access / The device is offline
internal object BackendClientCasesParity :
    SuspendingParitySubject<BackendClientCasesParity.Input, BackendClientCasesParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 以正式的用戶端執行一個案例
     *
     * @param input 案例輸入
     * @return 要求的 token、送出的次數與結果
     */
    override suspend fun compute(input: Input): Expected {
        val tokens = MockAppCheckTokens(*input.tokens.map(::result).toTypedArray())
        val backend = ParityBackend.answering { index -> input.responses.getOrNull(index) }

        val loaded = makeBackendClient(backend.engine, tokens).load(route(input.route), ::marker)

        return Expected(
            tokenRequests = tokens.requests.map(::kind),
            requestCount = backend.requestCount,
            marker = (loaded as? BackendResult.Success)?.value,
            failure = (loaded as? BackendResult.Failed)?.let { ParityNetworkFailure.of(it.failure) },
        )
    }

    /**
     * 讀出回應內容的標記
     *
     * @param body 回應內容
     * @return 標記；內容沒有標記或不是 JSON 時為 `null`
     */
    private fun marker(body: String): String? = try {
        Json
            .parseToJsonElement(body)
            .jsonObject["marker"]
            ?.jsonPrimitive
            ?.content
    } catch (_: IllegalArgumentException) {
        null
    }

    /**
     * 把案例的路由換成正式的路由
     *
     * @param route 案例的路由
     * @return 用戶端使用的路由
     */
    private fun route(route: Route): BackendRoute = when (route) {
        Route.EXCHANGE_RATES -> BackendRoute.ExchangeRates("TWD")
        Route.AI_CREDENTIALS -> BackendRoute.AICredentials(body = "{}")
    }

    /**
     * 把案例的結果換成 App Check 的答覆
     *
     * @param outcome 案例的結果
     * @return 假的 token 或給不出的原因
     */
    private fun result(outcome: TokenOutcome): AppCheckTokenResult = when (outcome) {
        TokenOutcome.TOKEN -> MockAppCheckTokens.issued("test-token")
        TokenOutcome.SERVER_UNREACHABLE -> AppCheckTokenResult.Unreachable
        TokenOutcome.ATTESTATION_NOT_SUPPORTED -> AppCheckTokenResult.Refused
    }

    /**
     * 把要求的 token 寫成案例表的名稱
     *
     * @param kind 要求的 token
     * @return 案例表的 token 種類
     */
    private fun kind(kind: AppCheckTokenKind): TokenKind = when (kind) {
        AppCheckTokenKind.CACHED -> TokenKind.CACHED
        AppCheckTokenKind.RENEWED -> TokenKind.RENEWED
        AppCheckTokenKind.LIMITED_USE -> TokenKind.LIMITED_USE
    }

    /** 案例使用的路由 */
    @Serializable
    enum class Route {

        /** 匯率，和幣別清單的行為相同 */
        @SerialName("exchangeRates")
        EXCHANGE_RATES,

        /** AI 摘要的憑證 */
        @SerialName("aiCredentials")
        AI_CREDENTIALS,
    }

    /** App Check 對一次要求的答覆 */
    @Serializable
    enum class TokenOutcome {

        /** 取得 token */
        @SerialName("token")
        TOKEN,

        /** 連不上 App Check 的伺服器 */
        @SerialName("serverUnreachable")
        SERVER_UNREACHABLE,

        /** 裝置不支援驗證 */
        @SerialName("attestationNotSupported")
        ATTESTATION_NOT_SUPPORTED,
    }

    /** 要求的 token 種類 */
    @Serializable
    enum class TokenKind {

        /** 可以重複使用，沒過期時不換新 */
        @SerialName("cached")
        CACHED,

        /** 可以重複使用，一律換新 */
        @SerialName("renewed")
        RENEWED,

        /** 有效時間較短，每次都是新的 */
        @SerialName("limitedUse")
        LIMITED_USE,
    }

    /**
     * 案例輸入
     *
     * @property route 呼叫的路由
     * @property tokens 依序取 token 的結果
     * @property responses 依序收到的回應；`null` 代表連線中斷
     */
    @Serializable
    class Input(
        val route: Route,
        val tokens: List<TokenOutcome>,
        val responses: List<ParityHttpResponse?>,
    )

    /**
     * 案例結果
     *
     * @property tokenRequests 依序要求的 token 種類
     * @property requestCount 送到後端的請求次數
     * @property marker 呼叫端收到的內容標記；失敗時為 `null`
     * @property failure 失敗的類別；成功時為 `null`
     */
    @Serializable
    class Expected(
        val tokenRequests: List<TokenKind>,
        val requestCount: Int,
        val marker: String?,
        val failure: ParityNetworkFailure?,
    )
}
