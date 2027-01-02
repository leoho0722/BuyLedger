@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryFailure
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryPhase
import com.leoho.buyledger.shared.presentation.campaigns.CampaignAutoCloseSchedule
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignFormPhase
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignReminderQueue
import com.leoho.buyledger.shared.presentation.customers.CustomersContent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardContent
import com.leoho.buyledger.shared.presentation.insights.InsightsContent
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementContent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementContent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementContent
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementContent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailContent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderlist.OrderListLoadState
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeContent
import com.leoho.buyledger.shared.presentation.quote.QuoteRateStatus
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import com.leoho.buyledger.shared.presentation.session.SessionScenePhase
import com.leoho.buyledger.shared.presentation.settings.AIModelOptions
import com.leoho.buyledger.shared.presentation.settings.SettingsIntent
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestCoroutineScheduler
import kotlinx.coroutines.test.runTest
import org.koin.core.Koin
import org.koin.core.module.Module
import org.koin.dsl.module
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertSame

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
    fun buildFXStore_測試容器_讀到平台的幣別清單() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildFXStore()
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
        val content = store.state
            .first {
                it.content.rateStatus != QuoteRateStatus.Loading && it.content.availableCurrencyCodes.size == 2
            }.content

        // Then
        // 平台回傳的匯率表是空的，所以來源幣別沒有匯率
        assertEquals(QuoteRateStatus.Unavailable(failure = null), content.rateStatus)
        assertEquals(listOf("JPY", "KRW"), content.availableCurrencyCodes)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立 AI 摘要的 Store，並經後端的能力取得憑證 */
    @Test
    fun buildAISummaryStore_後端不再提供_顯示不再提供() = runTest {
        // Given
        val koin = makeKoin(testScheduler, overrides = listOf(makeVirtualTimeEnvironment(testScheduler)))

        // When
        val store = koin.buildAISummaryStore(prompt = "摘要", providerId = "anthropic", chosenModel = null)
        val phase = store.state.first { it.phase != AISummaryPhase.Streaming }.phase

        // Then
        assertEquals(AISummaryPhase.Failed(AISummaryFailure.NotOffered), phase)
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
            appVersion = "3.0.0 (1)",
            legacyData = LegacyDataState.IMPORTED,
        )
        val codes = store.state.first { it.availableCurrencyCodes == listOf("JPY", "TWD") }.availableCurrencyCodes

        // Then
        assertEquals(listOf("JPY", "TWD"), codes)
        assertEquals("3.0.0 (1)", store.state.value.appVersion)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證設定頁的 Store 經後端的能力取得模型選單，並照設定決定能不能自行輸入模型 */
    @Test
    fun buildSettingsStore_畫面出現_讀到後端的模型選單() = runTest {
        for (allowsCustomAIModels in listOf(true, false)) {
            // Given
            val configuration = makeConfiguration().copy(allowsCustomAIModels = allowsCustomAIModels)
            val environment = makeVirtualTimeEnvironment(testScheduler)
            val koin = makeKoin(testScheduler, configuration, overrides = listOf(environment))
            val store = koin.buildSettingsStore(appVersion = "3.0.0 (1)", legacyData = LegacyDataState.ABSENT)

            // When
            store.send(SettingsIntent.ScreenAppeared)
            val state = store.state.first { it.aiModelOptions != AIModelOptions.Loading }

            // Then
            assertEquals("example-model", state.aiModel.id)
            assertEquals(allowsCustomAIModels, state.allowsCustomAIModel)
            store.close()
            koin.get<CoroutineScope>(environmentScope).cancel()
        }
    }

    /** 驗證共用模組加上平台能力就能建立主檔管理的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildLookupManagementStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildLookupManagementStore(LookupManagementKind.CATEGORY)
        val content = store.state.first { it.content != LookupManagementContent.Loading }.content

        // Then
        assertEquals(LookupManagementContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立付款方式管理的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildPaymentMethodManagementStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildPaymentMethodManagementStore()
        val content = store.state.first { it.content != PaymentMethodManagementContent.Loading }.content

        // Then
        assertEquals(PaymentMethodManagementContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立費用項目管理的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildFeeItemManagementStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildFeeItemManagementStore()
        val content = store.state.first { it.content != FeeItemManagementContent.Loading }.content

        // Then
        assertEquals(FeeItemManagementContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立訂單來源管理的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildOrderSourceManagementStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildOrderSourceManagementStore()
        val content = store.state.first { it.content != OrderSourceManagementContent.Loading }.content

        // Then
        assertEquals(OrderSourceManagementContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立開團清單的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildCampaignListStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildCampaignListStore(windowId = "window")
        val content = store.state.first { it.content != CampaignListContent.Loading }.content

        // Then
        assertEquals(CampaignListContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立開團詳情的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildCampaignDetailStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildCampaignDetailStore(
            windowId = "window",
            campaignId = "campaign",
            isShowingUnpaidOnly = false,
        )
        val content = store.state.first { it.content != CampaignDetailContent.Loading }.content

        // Then
        assertEquals(CampaignDetailContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立開團表單的 Store；讀不到要編輯的開團時顯示讀取失敗 */
    @Test
    fun buildCampaignEditFormStore_測試容器編輯開團_顯示讀取失敗() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildCampaignEditFormStore(windowId = "window", campaignId = "campaign")
        val phase = store.state.first { it.phase != CampaignFormPhase.LOADING }.phase

        // Then
        assertEquals(CampaignFormPhase.LOAD_FAILED, phase)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立訂單清單的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildOrderListStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildOrderListStore()
        val loadState = store.state.first { it.loadState != OrderListLoadState.LOADING }.loadState

        // Then
        assertEquals(OrderListLoadState.FAILED, loadState)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立訂單詳情的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildOrderDetailStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildOrderDetailStore(orderId = "order")
        val content = store.state.first { it.content != OrderDetailContent.Loading }.content

        // Then
        assertEquals(OrderDetailContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立合併訂單的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildOrderMergeStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildOrderMergeStore(primaryId = "order")
        val content = store.state.first { it.content != OrderMergeContent.Loading }.content

        // Then
        assertEquals(OrderMergeContent.Failed, content)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立訂單表單的 Store；讀不到要編輯的訂單時顯示讀取失敗 */
    @Test
    fun buildOrderEditStore_測試容器編輯訂單_顯示讀取失敗() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildOrderEditStore(OrderEditSeed.Existing("order"))
        val phase = store.state
            .first { it.content.phase != OrderEditPhase.Loading }
            .content.phase

        // Then
        assertEquals(OrderEditPhase.LoadFailed, phase)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證共用模組加上平台能力就能建立 App 層級的 Store，而且讀得到呼叫端傳入的啟動準備 */
    @Test
    fun buildAppSessionStore_測試容器_收到啟動準備的結果() = runTest {
        // Given
        val koin = makeKoin(testScheduler)

        // When
        val store = koin.buildAppSessionStore(ReadyLaunchPreparer())
        val phase = store.state.first { it.phase !is LaunchPhase.Preparing }.phase

        // Then
        assertEquals(LaunchPhase.DataAvailable, phase)
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證回到前景時，App 層級的 Store 讓讀取失敗的帳本查詢再讀一次 */
    @Test
    fun buildAppSessionStore_讀取失敗後回到前景_查詢再讀一次() = runTest {
        // Given
        val koin = makeKoin(testScheduler)
        val readCount = MutableStateFlow(0)
        val subscription = launch {
            koin
                .get<LedgerQueries>()
                .orders.results
                .collect { readCount.update { it + 1 } }
        }
        readCount.first { it == 1 }
        val store = koin.buildAppSessionStore(ReadyLaunchPreparer())
        store.state.first { it.phase == LaunchPhase.DataAvailable }

        // When
        store.send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.ACTIVE))

        // Then
        assertEquals(2, readCount.first { it > 1 })
        subscription.cancel()
        store.close()
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證開團清單的 Store 重新建立時沿用同一份評估日期，同一天不會再評估一次自動停止收單 */
    @Test
    fun presentationModule_取得兩次_是同一個評估日期() {
        // Given
        val koin = makeKoin(TestCoroutineScheduler())

        // When / Then
        assertSame(koin.get<CampaignAutoCloseSchedule>(), koin.get<CampaignAutoCloseSchedule>())
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /** 驗證每個 Store 取得同一份行事曆提醒：同一個開團不會同時建立兩個事件，清單也收得到表單與詳情的結果 */
    @Test
    fun presentationModule_取得兩次_是同一份行事曆提醒() {
        // Given
        val koin = makeKoin(TestCoroutineScheduler())

        // When / Then
        assertSame(koin.get<CampaignReminderQueue>(), koin.get<CampaignReminderQueue>())
        koin.get<CoroutineScope>(environmentScope).cancel()
    }

    /**
     * 建立共用模組加上平台替身的獨立容器
     *
     * @param scheduler Store 的兩個派送器使用的排程器
     * @param configuration 由平台決定的設定；沒有指定時不允許自行輸入 AI 摘要的模型
     * @param overrides 最後才加入的模組，取代前面同型別的註冊
     * @return 新的獨立容器
     */
    private fun makeKoin(
        scheduler: TestCoroutineScheduler,
        configuration: SharedConfiguration = makeConfiguration(),
        overrides: List<Module> = emptyList(),
    ): Koin = makeIsolatedKoin(
        configuration,
        platformModules = listOf(
            makePlatformModule(scheduler),
            makeCapabilityBindings(),
            capabilityModule(configuration),
        ) + overrides,
    )

    /**
     * 讓 App 範圍的工作也用虛擬時間
     *
     * 在其他執行緒執行時，虛擬時間會直接跳到等待憑證或模型選單的上限
     *
     * @param scheduler 測試的排程器
     * @return 取代 App 範圍的模組
     */
    private fun makeVirtualTimeEnvironment(scheduler: TestCoroutineScheduler): Module = module {
        single<CoroutineScope>(environmentScope) {
            CoroutineScope(SupervisorJob() + StandardTestDispatcher(scheduler))
        }
    }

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

/** 一開始就可以使用資料的啟動準備 */
private class ReadyLaunchPreparer : AppLaunchPreparer {

    /**
     * 第一個畫面使用的結果
     *
     * @return 還在準備
     */
    override fun currentReadiness(): LaunchReadiness = LaunchReadiness.Preparing(isUpdatingData = false)

    /**
     * 送出一次資料可用
     *
     * @param emitter 接收結果的物件
     */
    override suspend fun prepare(emitter: LaunchReadinessEmitter) {
        emitter.emit(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT))
    }

    /**
     * 測試沒有需要處置的情況
     *
     * @param resolutionCode 不使用
     * @param explanation 不使用
     */
    override suspend fun resolve(resolutionCode: String, explanation: String) = Unit
}
