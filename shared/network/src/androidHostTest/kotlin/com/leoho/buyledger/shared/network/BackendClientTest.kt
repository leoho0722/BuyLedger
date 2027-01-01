package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.NetworkFailure
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import java.io.IOException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.time.Duration.Companion.seconds

/** 測試 [BackendClient] 送出的請求、時限與取消；重試與分類的組合見 `backend-client-cases.json` */
@OptIn(ExperimentalCoroutinesApi::class)
class BackendClientTest {

    /** 契約的樣本檔 */
    private val contract = ContractSamples()

    // spectra-scenario: backend-client-access / Loading exchange rates
    /** 驗證取得匯率時 token 只在標頭，網址沒有 token */
    @Test
    fun load_匯率_token只在標頭() = runTest {
        // Given
        val engine = makeBackendEngine("ok")
        val client = makeBackendClient(engine)

        // When
        val result = client.load(BackendRoute.ExchangeRates("TWD")) { it }

        // Then
        val request = engine.requestHistory.single()
        assertEquals(BackendResult.Success("ok"), result)
        assertEquals(HttpMethod.Get, request.method)
        assertEquals("https://$TEST_HOST/v1/exchange-rates/TWD", request.url.toString())
        assertEquals(listOf("test-token"), request.headers.getAll("X-Firebase-AppCheck"))
        assertEquals("", request.bodyText())
    }

    // spectra-scenario: backend-client-access / Requesting an AI credential
    /** 驗證 AI 憑證以 POST 送出 JSON 並使用 limited-use token，之後的匯率使用一般的 token */
    @Test
    fun load_憑證之後取得匯率_各用自己的token() = runTest {
        // Given
        val engine = makeBackendEngine("ok")
        val tokens = MockAppCheckTokens()
        val client = makeBackendClient(engine, tokens)

        // When
        client.load(BackendRoute.AICredentials(body = """{"provider":"anthropic"}""")) { it }
        client.load(BackendRoute.ExchangeRates("TWD")) { it }

        // Then
        val credential = engine.requestHistory.first()
        assertEquals(HttpMethod.Post, credential.method)
        assertEquals("application/json", credential.body.contentType.toString())
        assertEquals("""{"provider":"anthropic"}""", credential.bodyText())
        assertEquals(listOf(AppCheckTokenKind.LIMITED_USE, AppCheckTokenKind.CACHED), tokens.requests)
    }

    // spectra-scenario: backend-client-access / The backend rejects an old token
    /** 驗證回應 401 之後以換新的 token 再送一次相同的請求 */
    @Test
    fun load_第一次回應401_以新的token再送一次() = runTest {
        // Given
        val engine = makeBackendEngine { request ->
            val isRenewed = request.headers["X-Firebase-AppCheck"] == "renewed-token"
            respond("second", if (isRenewed) HttpStatusCode.OK else HttpStatusCode.Unauthorized)
        }
        val client = makeBackendClient(engine)

        // When
        val result = client.load(BackendRoute.Currencies) { it }

        // Then
        assertEquals(BackendResult.Success("second"), result)
        assertEquals(
            1,
            engine.requestHistory
                .map { it.url }
                .distinct()
                .size,
        )
        assertEquals(2, engine.requestHistory.size)
    }

    // spectra-scenario: backend-client-access / A later backend answers with a new error code
    /** 驗證不認得的錯誤代碼和沒有內容的回應得到相同的失敗 */
    @Test
    fun load_不認得的錯誤代碼_和沒有內容時相同() = runTest {
        // Given
        val bodies = listOf(contract.read("error-unknown-code.json"), "")

        // When
        val results = bodies.map { body ->
            makeBackendClient(makeBackendEngine(body, statusCode = 503)).load(BackendRoute.Currencies) { it }
        }

        // Then
        val expected = BackendResult.Failed(NetworkFailure.Http(503))
        assertEquals<List<BackendResult<String>>>(listOf(expected, expected), results)
    }

    /** 驗證轉址的回應直接視為失敗，token 不會送到其他主機 */
    @Test
    fun load_回應轉址_不跟隨() = runTest {
        // Given
        val engine = makeBackendEngine {
            respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://other.example.invalid/"))
        }

        // When
        val result = makeBackendClient(engine).load(BackendRoute.Currencies) { it }

        // Then
        assertEquals(BackendResult.Failed(NetworkFailure.Http(302)), result)
        assertEquals(1, engine.requestHistory.size)
    }

    // spectra-scenario: backend-client-access / A fresh clone without a configured host
    /** 驗證主機不能使用時不要求 token，也不送出請求 */
    @Test
    fun load_主機不能使用_不要求token也不送出() = runTest {
        // Given
        val engine = makeBackendEngine("ok")
        val tokens = MockAppCheckTokens()

        // When
        val results = listOf("", "https://$TEST_HOST").map { host ->
            makeBackendClient(engine, tokens, host).load(BackendRoute.Currencies) { it }
        }

        // Then
        val expected = BackendResult.Failed(NetworkFailure.Transport)
        assertEquals<List<BackendResult<String>>>(listOf(expected, expected), results)
        assertEquals(0, tokens.requests.size + engine.requestHistory.size)
    }

    /** 驗證 15 秒內拿不到 token 時是傳輸失敗，不送出請求，並留下一則警告 */
    @Test
    fun load_token超過15秒_傳輸失敗() = runTest {
        // Given
        val engine = makeBackendEngine("ok")
        val warnings = mutableListOf<String>()
        val client = makeBackendClient(engine, makeTokenSource { awaitCancellation() }, logWarning = warnings::add)

        // When
        val result = client.load(BackendRoute.Currencies) { it }

        // Then
        assertEquals(BackendResult.Failed(NetworkFailure.Transport), result)
        assertEquals(15.seconds.inWholeMilliseconds, currentTime)
        assertEquals(0, engine.requestHistory.size)
        assertEquals(listOf("取得 App Check token 逾時"), warnings)
    }

    /** 驗證 15 秒內沒有回應時是傳輸失敗，不重試 */
    @Test
    fun load_回應超過15秒_傳輸失敗() = runTest {
        // Given
        // `requestHistory` 只有完成的請求，所以自己計數
        var requestCount = 0
        val engine = makeBackendEngine {
            requestCount += 1
            awaitCancellation()
        }

        // When
        val result = makeBackendClient(engine).load(BackendRoute.Currencies) { it }

        // Then
        assertEquals(BackendResult.Failed(NetworkFailure.Transport), result)
        assertEquals(15.seconds.inWholeMilliseconds, currentTime)
        assertEquals(1, requestCount)
    }

    /** 驗證取得 token 與送出請求各有 15 秒，加起來超過 15 秒仍取得內容 */
    @Test
    fun load_token與回應各花10秒_取得內容() = runTest {
        // Given
        val engine = makeBackendEngine {
            delay(10.seconds)
            respond("ok")
        }
        val tokens = makeTokenSource {
            delay(10.seconds)
            MockAppCheckTokens.issued("test-token")
        }

        // When
        val result = makeBackendClient(engine, tokens).load(BackendRoute.Currencies) { it }

        // Then
        assertEquals(BackendResult.Success("ok"), result)
        assertEquals(20.seconds.inWholeMilliseconds, currentTime)
    }

    /** 驗證取得 token 的實作丟出錯誤時是 App 驗證失敗；送出請求時丟出錯誤是傳輸失敗 */
    @Test
    fun load_實作丟出錯誤_依步驟分類() = runTest {
        // Given
        val tokenFailure = makeBackendClient(makeBackendEngine("ok"), makeTokenSource { error("test-token") })
        val requestFailure = makeBackendClient(makeBackendEngine { throw IOException("test-token") })

        // When
        val results = listOf(tokenFailure, requestFailure).map { it.load(BackendRoute.Currencies) { body -> body } }

        // Then
        assertEquals<List<BackendResult<String>>>(
            listOf(
                BackendResult.Failed(NetworkFailure.AppVerificationFailed),
                BackendResult.Failed(NetworkFailure.Transport),
            ),
            results,
        )
        // 結果沒有例外的訊息，印出時不會有 token
        assertFalse("test-token" in results.toString())
    }

    // spectra-scenario: backend-client-access / The screen closes between the two attempts
    /** 驗證等待換新的 token 時被取消就立刻結束，不送出第二個請求，也不當成逾時；實作沒有理會取消時也一樣 */
    @Test
    fun load_等待新的token時被取消_不送出第二個請求() = runTest {
        for (ignoresCancellation in listOf(false, true)) {
            // Given
            val engine = makeBackendEngine("", statusCode = 401)
            val renewal = CompletableDeferred<AppCheckTokenResult>()
            val warnings = mutableListOf<String>()
            val client = makeBackendClient(
                engine,
                makeTokenSource { kind ->
                    when {
                        kind == AppCheckTokenKind.CACHED -> MockAppCheckTokens.issued("test-token")
                        ignoresCancellation -> withContext(NonCancellable) { renewal.await() }
                        else -> renewal.await()
                    }
                },
                logWarning = warnings::add,
            )
            val loading = launch { client.load(BackendRoute.Currencies) { it } }
            runCurrent()

            // When
            loading.cancel()
            renewal.complete(MockAppCheckTokens.issued("renewed-token"))
            loading.join()

            // Then
            assertEquals(1, engine.requestHistory.size, "ignoresCancellation=$ignoresCancellation")
            assertEquals(emptyList(), warnings, "ignoresCancellation=$ignoresCancellation")
        }
    }

    /**
     * 建立以函式回答的 token 來源
     *
     * @param answer 對每次要求的回答
     * @return 使用 [answer] 的 token 來源
     */
    private fun makeTokenSource(answer: suspend (AppCheckTokenKind) -> AppCheckTokenResult): AppCheckTokenSource =
        object : AppCheckTokenSource {

            /**
             * 以 [answer] 回答
             *
             * @param kind 要取得哪一種
             * @return [answer] 的結果
             */
            override suspend fun token(kind: AppCheckTokenKind): AppCheckTokenResult = answer(kind)
        }
}
