package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AiModelMenuResult
import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.CurrencyRefreshResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateResult
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.network.AppCheckTokenKind
import com.leoho.buyledger.shared.network.AppCheckTokenResult
import com.leoho.buyledger.shared.network.AppCheckTokenSource
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockEngineConfig
import io.ktor.client.engine.mock.respond
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

/** 測試後端的能力接進容器；請求與快取的規則由 `:network` 的測試驗證 */
class BackendNetworkBindingsTest {

    /** 依序記下的警告 */
    private val warnings = mutableListOf<String>()

    /** 驗證容器的匯率由後端提供，請求送往設定的主機 */
    @Test
    fun exchangeRates_後端的平台綁定_向設定的主機取得匯率() = runTest {
        // Given
        val engine = makeEngine(body = """{"base": "KRW", "updatedAt": 1766707200, "rates": {"TWD": "0.0228"}}""")
        val environment = makeEnvironment(engine)

        // When
        val result = environment.koin.get<ExchangeRateProvider>().fetchLatest("KRW")

        // Then
        assertIs<ExchangeRateResult.Success>(result)
        assertEquals(listOf(HOST), engine.requestHistory.map { it.url.host })
        environment.close()
    }

    /** 驗證容器的幣別清單使用帳本的快取：資料庫沒有開啟時不送請求，並記下原因 */
    @Test
    fun currencyCatalog_資料庫沒有開啟_記下原因而且不送請求() = runTest {
        // Given
        val engine = makeEngine(body = "{}")
        val environment = makeEnvironment(engine)

        // When
        val result = environment.koin.get<CurrencyCatalogProvider>().refreshIfStale(maxAgeSeconds = 60)

        // Then
        assertEquals(CurrencyRefreshResult.StorageFailed, result)
        assertEquals(listOf("幣別清單的快取讀寫失敗：DatabaseUnavailable"), warnings)
        assertEquals(0, engine.requestHistory.size)
        environment.close()
    }

    /** 驗證讀寫失敗時只記下種類與例外的類別，不含例外的訊息 */
    @Test
    fun logText_讀寫丟出例外_只有種類與例外的類別() {
        // Given
        val cause = IllegalStateException("INSERT INTO currency /data/user/0/ledger.db")
        val failures = listOf(PersistenceFailure.FetchFailed(cause), PersistenceFailure.SaveFailed(cause))

        // Then
        val expected = listOf("FetchFailed：IllegalStateException", "SaveFailed：IllegalStateException")
        assertEquals(expected, failures.map { it.logText })
    }

    /** 驗證容器的 AI 憑證與模型選單由後端提供，請求送往設定的主機 */
    @Test
    fun backendAi_後端的平台綁定_向設定的主機取得選單() = runTest {
        // Given
        val engine = makeEngine(body = """{"providers": []}""")
        val environment = makeEnvironment(engine)

        // When
        val result = environment.koin.get<BackendAiService>().fetchModelMenu()

        // Then
        assertEquals(AiModelMenuResult.Success(emptyList()), result)
        assertEquals(listOf("https://$HOST/v1/ai-models"), engine.requestHistory.map { it.url.toString() })
        environment.close()
    }

    /**
     * 每個請求都回覆同一份內容的 engine
     *
     * @receiver 提供派送器的測試；engine 用自己的派送器時，虛擬時間會直接走到逾時
     * @param body 回應的內容
     * @return 記下請求的 engine
     */
    private fun TestScope.makeEngine(body: String): MockEngine = MockEngine(
        MockEngineConfig().apply {
            dispatcher = StandardTestDispatcher(testScheduler)
            addHandler { respond(body) }
        },
    )

    /**
     * 只有網路能力是正式的環境
     *
     * @receiver 提供派送器的測試
     * @param engine 送出請求的 engine
     * @return 有自己容器的新環境
     */
    private fun TestScope.makeEnvironment(engine: MockEngine): AndroidSharedEnvironment = makeHostEnvironment(
        dispatcher = StandardTestDispatcher(testScheduler),
        bindings = makeHostBindings().copy(
            network = makeBackendNetworkBindings(engine, HOST, FixedAppCheckTokens(), warnings::add),
        ),
    )
}

/** 每次都交回同一個 token */
private class FixedAppCheckTokens : AppCheckTokenSource {

    /**
     * 交回固定的 token
     *
     * @param kind 不使用
     * @return 固定的 token
     */
    override suspend fun token(kind: AppCheckTokenKind): AppCheckTokenResult =
        AppCheckTokenResult.Issued(SecretText("app-check-token"))
}

/** 測試使用的後端主機 */
private const val HOST = "api.example.com"
