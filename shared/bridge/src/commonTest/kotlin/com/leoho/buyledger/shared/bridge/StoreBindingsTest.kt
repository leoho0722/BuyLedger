@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryFailure
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryPhase
import com.leoho.buyledger.shared.presentation.customers.CustomersContent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardContent
import com.leoho.buyledger.shared.presentation.insights.InsightsContent
import com.leoho.buyledger.shared.presentation.quote.QuoteRateStatus
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestCoroutineScheduler
import kotlinx.coroutines.test.runTest
import org.koin.core.Koin
import org.koin.core.module.Module
import org.koin.dsl.module

/** 各畫面的 Store 由容器組裝的單元測試；漏登記依賴時建立失敗 */
class StoreBindingsTest {

    /** 回報過的錯誤種類 */
    private val faults = mutableListOf<StoreFaultKind>()

    /** 驗證共用模組加上各平台提供的綁定就能建立客戶頁的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildCustomersStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildCustomersStore()
        val content = store.state.first { it.content != CustomersContent.Loading }.content

        // Then
        // 資料庫沒有開啟，所以查詢的結果是讀取失敗
        assertEquals(CustomersContent.Failed, content)
        assertEquals(listOf(StoreFaultKind.LOAD_FAILED), faults)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立總覽的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildDashboardStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildDashboardStore()
        val content = store.state.first { it.content !is DashboardContent.Loading }.content

        // Then
        assertEquals(DashboardContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立分析的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildInsightsStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildInsightsStore()
        val content = store.state.first { it.content != InsightsContent.Loading }.content

        // Then
        assertEquals(InsightsContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立匯率頁的 Store，而且讀得到平台提供的幣別清單 */
    @Test
    fun buildFxStore_測試容器_讀到平台的幣別清單() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildFxStore()
        val content = store.state.first { !it.content.isLoading && it.content.availableCurrencyCodes.size == 2 }.content

        // Then
        assertEquals(listOf("JPY", "KRW"), content.availableCurrencyCodes)
        assertNull(content.loadFailure)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立報價的 Store，而且讀得到平台提供的匯率與幣別清單 */
    @Test
    fun buildQuoteStore_測試容器_讀到平台的匯率與幣別清單() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildQuoteStore()
        val content = store.state.first {
            it.content.rateStatus != QuoteRateStatus.Loading && it.content.availableCurrencyCodes.size == 2
        }.content

        // Then
        // 平台回傳的匯率表是空的，所以來源幣別沒有匯率
        assertEquals(QuoteRateStatus.Unavailable(failure = null), content.rateStatus)
        assertEquals(listOf("JPY", "KRW"), content.availableCurrencyCodes)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立 AI 摘要的 Store，並經內建金鑰的讀取能力取得金鑰 */
    @Test
    fun buildAiSummaryStore_測試容器沒有金鑰_顯示未設定() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildAiSummaryStore(prompt = "摘要", providerId = "anthropic", model = "model")
        val phase = store.state.first { it.phase != AiSummaryPhase.Streaming }.phase

        // Then
        assertEquals(AiSummaryPhase.Failed(AiSummaryFailure.NotConfigured), phase)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立設定頁的 Store，並讀得到幣別清單 */
    @Test
    fun buildSettingsStore_測試容器_讀到平台的幣別清單() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildSettingsStore(
            authenticationReason = "解鎖",
            appVersion = "3.0.0 (1)",
            showsMigrationStatusEntry = true,
        )
        val codes = store.state.first { it.availableCurrencyCodes == listOf("JPY", "TWD") }.availableCurrencyCodes

        // Then
        assertEquals(listOf("JPY", "TWD"), codes)
        assertEquals("3.0.0 (1)", store.state.value.appVersion)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /**
     * 建立共用模組加上平台替身的獨立容器
     *
     * @param scheduler Store 的兩個派送器使用的排程器
     * @return 新的獨立容器
     */
    private fun makeKoin(scheduler: TestCoroutineScheduler): Koin = makeIsolatedKoin(
        makeConfiguration(),
        platformModules = listOf(makePlatformModule(scheduler), makeCapabilityBindings(), capabilityModule()),
    )

    /**
     * 平台模組的替身
     *
     * @param scheduler Store 的兩個派送器使用的排程器
     * @return 註冊 [DriverFactory]、[NameCollator] 與 [StoreRuntime] 單例的模組
     */
    private fun makePlatformModule(scheduler: TestCoroutineScheduler): Module = module {
        single<DriverFactory> { makeUnopenedDriverFactory() }
        single<NameCollator> { NameCollator { lhs, rhs -> lhs.compareTo(rhs) } }
        single {
            StoreRuntime(
                mainDispatcher = StandardTestDispatcher(scheduler),
                computeDispatcher = StandardTestDispatcher(scheduler),
                isMainThread = { true },
                faultReporter = object : StoreFaultReporter {
                    /**
                     * 記下錯誤的種類
                     *
                     * @param kind 錯誤的種類
                     * @param detail 不使用
                     */
                    override fun report(kind: StoreFaultKind, detail: String) {
                        faults.add(kind)
                    }
                },
            )
        }
    }
}
