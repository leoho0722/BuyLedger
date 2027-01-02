@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.campaigns

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CampaignRemoval
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.HeldDispatcher
import com.leoho.buyledger.shared.presentation.MockLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.ResidentTabActivity
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.finishHeldComputations
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.ControlledEnvironmentEvents
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.makeLedgerOrder
import com.leoho.buyledger.shared.presentation.statistics.publishLedger
import com.leoho.buyledger.shared.presentation.statistics.taipeiCalendar
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.time.Instant

/** 開團清單的 `StoreTester` */
private typealias ListTester = StoreTester<CampaignListState, CampaignListIntent, CampaignListOutput>

/** 測試開團清單的 Store：讀取、篩選、導覽、刪除、自動停止收單與行事曆提醒的結果 */
class CampaignListStoreTest {

    /** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 由測試送出結果的訂單查詢 */
    private val orderSource = MockLedgerQuerySource<List<LedgerOrder>>()

    /** 由測試送出結果的開團查詢 */
    private val campaignSource = MockLedgerQuerySource<List<Campaign>>()

    /** 開團寫入的替身 */
    private val edits = MockCampaignEdits()

    /** 和寫入共用呼叫紀錄的行事曆 */
    private val scheduler = MockCalendarReminderScheduler(edits.calls)

    /** 系統設定的替身 */
    private val opener = MockSystemSettingsOpener()

    /** 自動停止收單的評估紀錄 */
    private val schedule = CampaignAutoCloseSchedule()

    /** 清單使用的行事曆提醒，建立清單時一起建立；測試代替表單與詳情提出要求 */
    private lateinit var reminderQueue: CampaignReminderQueue

    /** 由測試送出的環境事件 */
    private val environment = ControlledEnvironmentEvents()

    /** 現在時間，一開始是台北的 2026-05-12 10:00 */
    private val clock = AdjustableClock(taipeiTime("2026-05-12T10:00:00"))

    /** 台北的曆法設定 */
    private val calendarSource = AdjustableCalendarSource()

    /** 持續收單的開團 */
    private val campaign = makeCampaign("A團")

    /** 屬於 [campaign] 的訂單，收款 1000 */
    private val order = makeLedgerOrder(
        id = "BL-1",
        chargedAmount = "1000",
        date = taipeiTime("2026-05-02T12:00:00"),
        campaignNames = listOf("A團"),
    )

    /** 結單日是昨天、仍在收單的開團 */
    private val overdue = makeCampaign("過期團").copy(closeDate = taipeiTime("2026-05-11T23:00:00"))

    /** 開團 A團 原本保存的提醒 */
    private val oldLink = CampaignReminderLink(campaign.id, "event-old", taipeiTime("2026-05-19T09:00:00"))

    /** 驗證第一次讀到開團時計算清單內容 */
    @Test
    fun results_第一次讀到開團_計算清單() = testList {
        // Given / When / Then
        loadLedger(listOf(campaign))
    }

    /** 驗證開團從未讀到時顯示失敗，重試與畫面再次出現都重新讀取兩個查詢 */
    @Test
    fun results_開團從未讀到_顯示失敗且可重試() = testList {
        // Given
        send(ListStarted)
        campaignSource.fail(changeSequence = 0)
        orderSource.succeed(emptyList(), changeSequence = 0)
        receive(ListLoadFailed) { copy(content = CampaignListContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(CampaignListIntent.RetryRequested) { copy(content = CampaignListContent.Loading) }
        testScope.testScheduler.runCurrent()

        // Then
        val sources = listOf(orderSource, campaignSource)
        assertEquals(listOf(1, 1), sources.map { it.reloadCount })

        // When
        campaignSource.fail(changeSequence = 0)
        receive(ListLoadFailed) { copy(content = CampaignListContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)
        send(CampaignListIntent.ScreenAppeared) { copy(content = CampaignListContent.Loading) }
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(listOf(2, 2), sources.map { it.reloadCount })
    }

    // spectra-scenario: campaign-management / Orders cannot be read
    /** 驗證第一次讀取時只有訂單失敗，仍列出開團並評估自動停止收單，但不顯示訂單彙總 */
    @Test
    fun results_第一次只有訂單讀取失敗_列出開團並評估停止收單() = testList {
        // Given
        edits.campaigns = listOf(campaign)
        send(ListStarted)

        // When
        val ledger = publishOrderFailure(listOf(campaign))

        // Then
        val content = expectedContent(listOf(campaign), orders = null)
        assertEquals(listOf<CampaignListFigures?>(null), items(content).map { it.figures })
        assertEquals(true, content.isOrderReadFailed)
        receive(ListLedgerReceived(ledger)) { copy(inputs = inputs.copy(ledger = ledger)) }
        receive(AutoCloseFinished)
        receive(ListCalculated(content, taipeiCalendar)) {
            copy(
                content = content,
                inputs = inputs.copy(calendarSettings = taipeiCalendar, referenceTime = clock.instant),
            )
        }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    // spectra-scenario: campaign-management / Orders can be read again
    /** 驗證沒有彙總時重試會重新讀取兩個查詢，讀到訂單後顯示彙總並移除說明 */
    @Test
    fun results_訂單讀取失敗後重試成功_顯示彙總() = testList {
        // Given
        val campaigns = listOf(campaign)
        val orders = listOf(order)
        edits.campaigns = campaigns
        send(ListStarted)
        val failed = publishOrderFailure(campaigns)
        val withoutFigures = expectedContent(campaigns, orders = null)
        receive(ListLedgerReceived(failed)) { copy(inputs = inputs.copy(ledger = failed)) }
        receive(AutoCloseFinished)
        receive(ListCalculated(withoutFigures, taipeiCalendar)) {
            copy(
                content = withoutFigures,
                inputs = inputs.copy(calendarSettings = taipeiCalendar, referenceTime = clock.instant),
            )
        }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(CampaignListIntent.RetryRequested) { copy(inputs = inputs.copy(referenceTime = null)) }
        receive(ListCalculated(withoutFigures, taipeiCalendar)) {
            copy(inputs = inputs.copy(referenceTime = clock.instant))
        }
        assertEquals(listOf(1, 1), listOf(orderSource.reloadCount, campaignSource.reloadCount))
        publishLedger(orderSource, campaignSource, orders, campaigns)

        // Then
        val ledger = CampaignLedger(campaigns, orders)
        receive(ListLedgerReceived(ledger)) { copy(inputs = inputs.copy(ledger = ledger)) }
        val restored = expectedContent(campaigns, orders = orders)
        assertEquals(listOf<String?>("1000"), receivables(restored))
        assertEquals(false, restored.isOrderReadFailed)
        receive(ListCalculated(restored, taipeiCalendar)) { copy(content = restored) }
    }

    // spectra-scenario: campaign-management / Orders fail after they were read
    /** 驗證讀到過訂單之後開團改名與新增、而訂單讀取失敗時，更新開團並保留原本的彙總，畫面再次出現時重新讀取 */
    @Test
    fun results_讀到過之後訂單讀取失敗_更新開團並保留彙總() = testList {
        // Given
        val loaded = loadLedger(listOf(campaign), listOf(order))
        val changed = listOf(campaign.copy(name = "B團"), makeCampaign("新團"))

        // When
        val failed = publishOrderFailure(changed, last = loaded)
        val kept = expectedContent(failed)

        // Then
        assertEquals(listOf("B團", "新團"), items(kept).map { it.name })
        assertEquals(listOf<String?>("1000", null), receivables(kept))
        assertEquals(true, kept.isOrderReadFailed)
        receive(ListLedgerReceived(failed)) { copy(inputs = inputs.copy(ledger = failed)) }
        receive(ListCalculated(kept, taipeiCalendar)) { copy(content = kept) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        send(CampaignListIntent.ScreenAppeared) { copy(inputs = inputs.copy(referenceTime = null)) }
        receive(ListCalculated(kept, taipeiCalendar)) {
            copy(inputs = inputs.copy(referenceTime = clock.instant))
        }
        assertEquals(listOf(1, 1), listOf(orderSource.reloadCount, campaignSource.reloadCount))
    }

    // spectra-scenario: campaign-management / Campaigns fail after they were read
    /** 驗證讀到過之後開團讀取失敗時，不以新的訂單配舊的開團，保留原本的內容並標示失敗，畫面再次出現時重新讀取 */
    @Test
    fun results_讀到過之後開團讀取失敗_保留原本的內容並可重新讀取() = testList {
        // Given
        val loaded = loadLedger(listOf(campaign), listOf(order))
        val changeSequence = maxOf(orderSource.nextSequence, campaignSource.nextSequence)

        // When
        orderSource.succeed(listOf(order.copy(campaignNames = listOf("B團"))), changeSequence)
        campaignSource.fail(changeSequence = changeSequence)

        // Then
        val failed = loaded.withFailedOrders(loaded.campaigns)
        receive(ListLedgerReceived(failed)) { copy(inputs = inputs.copy(ledger = failed)) }
        val kept = expectedContent(failed)
        assertEquals(listOf<String?>("1000"), receivables(kept))
        assertEquals(true, kept.isOrderReadFailed)
        receive(ListCalculated(kept, taipeiCalendar)) { copy(content = kept) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        send(CampaignListIntent.ScreenAppeared) { copy(inputs = inputs.copy(referenceTime = null)) }
        receive(ListCalculated(kept, taipeiCalendar)) {
            copy(inputs = inputs.copy(referenceTime = clock.instant))
        }
        assertEquals(listOf(1, 1), listOf(orderSource, campaignSource).map { it.reloadCount })
    }

    // spectra-scenario: campaign-management / Titles refresh when the app returns to the foreground
    // spectra-scenario: campaign-management / Titles refresh when the day changes while the app stays in the foreground
    /** 驗證回到前景與裝置時間大幅改變時以目前的時間重新計算清單 */
    @Test
    fun environment_回到前景或時間改變_以目前時間重新計算() = testList {
        // Given
        loadLedger(listOf(campaign))

        // When
        clock.instant = taipeiTime("2026-05-13T00:05:00")
        environment.send()

        // Then
        receive(ListEnvironmentChanged) { copy(inputs = inputs.copy(referenceTime = null)) }
        receive(AutoCloseFinished)
        val resumed = expectedContent(listOf(campaign))
        receive(ListCalculated(resumed, taipeiCalendar)) {
            copy(content = resumed, inputs = inputs.copy(referenceTime = clock.instant))
        }

        clock.instant = taipeiTime("2026-05-14T00:00:00")
        environment.send()
        receive(ListEnvironmentChanged) { copy(inputs = inputs.copy(referenceTime = null)) }
        receive(AutoCloseFinished)
        val changed = expectedContent(listOf(campaign))
        receive(ListCalculated(changed, taipeiCalendar)) {
            copy(content = changed, inputs = inputs.copy(referenceTime = clock.instant))
        }
    }

    // spectra-scenario: shared-presentation-store / An order changes while another tab is on screen
    // spectra-scenario: shared-presentation-store / The tab returns after a change
    // spectra-scenario: shared-presentation-store / Campaigns close automatically while the tab is off screen
    /** 驗證分頁不在畫面上時，帳本改變與隔天回到前景都不計算清單，但仍停止收單；回到畫面才以目前的時間計算一次 */
    @Test
    fun results_分頁不在畫面上_仍停止收單並在回到畫面時才計算() = testList {
        // Given
        loadLedger(listOf(campaign))
        send(CampaignListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }
        val closing = makeCampaign("今天團").copy(closeDate = taipeiTime("2026-05-12T12:00:00"))
        val ledger = CampaignLedger(listOf(campaign, closing), emptyList())
        edits.campaigns = ledger.campaigns

        // When
        publishLedger(orderSource, campaignSource, emptyList(), ledger.campaigns)
        receive(ListLedgerReceived(ledger)) {
            val tab = ResidentTabActivity(isVisible = false, isCalculationDeferred = true)
            copy(inputs = inputs.copy(ledger = ledger, tab = tab))
        }
        clock.instant = taipeiTime("2026-05-13T09:00:00")
        environment.send()
        receive(ListEnvironmentChanged) { copy(inputs = inputs.copy(referenceTime = null)) }
        receive(AutoCloseFinished)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(
            listOf(listOf<Any?>("saveCampaign", closing.copy(status = CampaignStatus.CLOSED), closing)),
            edits.writes,
        )
        send(CampaignListIntent.TabVisibilityChanged(isVisible = true)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isCatchingUp = true)))
        }
        val content = expectedContent(ledger)
        receive(ListCalculated(content, taipeiCalendar)) {
            copy(content = content, inputs = inputs.copy(referenceTime = clock.instant, tab = ResidentTabActivity()))
        }
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證離開期間跨日又收到新內容、沒有環境事件時，回到畫面以目前的時間計算 */
    @Test
    fun send_離開期間跨日且內容改變_回到畫面改用目前時間計算() = testList {
        // Given
        loadLedger(listOf(campaign))
        send(CampaignListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }

        // When
        clock.instant = taipeiTime("2026-05-13T09:00:00")
        val campaigns = listOf(campaign, makeCampaign("B團"))
        val ledger = CampaignLedger(campaigns, emptyList())
        publishLedger(orderSource, campaignSource, emptyList(), campaigns)
        receive(ListLedgerReceived(ledger)) {
            val tab = ResidentTabActivity(isVisible = false, isCalculationDeferred = true)
            copy(inputs = inputs.copy(ledger = ledger, tab = tab))
        }
        send(CampaignListIntent.TabVisibilityChanged(isVisible = true)) {
            val tab = ResidentTabActivity(isCatchingUp = true)
            copy(inputs = inputs.copy(referenceTime = null, tab = tab))
        }

        // Then
        val content = expectedContent(ledger)
        receive(ListCalculated(content, taipeiCalendar)) {
            copy(content = content, inputs = inputs.copy(referenceTime = clock.instant, tab = ResidentTabActivity()))
        }
    }

    // spectra-scenario: shared-presentation-store / The first content is computed off screen
    /** 驗證分頁還沒顯示過時第一次讀到帳本仍會計算清單 */
    @Test
    fun results_分頁不在畫面上時第一次讀到帳本_照常計算清單() = testList {
        // Given
        edits.campaigns = listOf(campaign)
        send(ListStarted)
        send(CampaignListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }

        // When
        val campaigns = listOf(campaign)
        val ledger = CampaignLedger(campaigns, emptyList())
        publishLedger(orderSource, campaignSource, emptyList(), campaigns)
        receive(ListLedgerReceived(ledger)) { copy(inputs = inputs.copy(ledger = ledger)) }
        receive(AutoCloseFinished)

        // Then
        val content = expectedContent(ledger)
        receive(ListCalculated(content, taipeiCalendar)) {
            copy(
                content = content,
                inputs = inputs.copy(calendarSettings = taipeiCalendar, referenceTime = clock.instant),
            )
        }
    }

    /** 驗證分頁不在畫面上時第一次讀取失敗，畫面出現時重新讀取 */
    @Test
    fun results_分頁不在畫面上時第一次讀取失敗_畫面出現時重新讀取() = testList {
        // Given
        send(ListStarted)
        send(CampaignListIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }
        campaignSource.fail(changeSequence = 0)
        orderSource.succeed(emptyList(), changeSequence = 0)
        receive(ListLoadFailed) { copy(content = CampaignListContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED)

        // When
        send(CampaignListIntent.ScreenAppeared) {
            copy(content = CampaignListContent.Loading, inputs = inputs.copy(tab = ResidentTabActivity()))
        }
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(listOf(1, 1), listOf(orderSource, campaignSource).map { it.reloadCount })
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證補算還沒完成時畫面出現不重新啟動計算，完成之後畫面出現照常重新計算 */
    @Test
    fun send_補算中畫面出現_完成前不重新啟動計算() = runTest {
        // 不用 `StoreTester`：要讓計算停在完成之前
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = false))
        val campaigns = listOf(campaign, makeCampaign("B團"))
        publishCampaigns(campaigns)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(CampaignListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)

        // When
        finishHeldComputations(computeDispatcher)
        store.send(CampaignListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(expectedContent(campaigns), store.state.value.content)
        assertEquals(1, computeDispatcher.heldCount)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證離開期間讀取失敗時，補算還沒完成也會在畫面出現時重新讀取，但不重新啟動計算 */
    @Test
    fun send_讀取失敗而且補算中畫面出現_重新讀取但不重新啟動計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = false))
        publishCampaigns(listOf(campaign, makeCampaign("B團")))
        publishOrderFailure(listOf(campaign))
        testScheduler.runCurrent()
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(CampaignListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, computeDispatcher.heldCount)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證畫面出現早於分頁回到畫面時只啟動一次計算 */
    @Test
    fun send_畫面出現早於分頁回到畫面_只計算一次() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = false))
        val campaigns = listOf(campaign, makeCampaign("B團"))
        publishCampaigns(campaigns)

        // When
        store.send(CampaignListIntent.ScreenAppeared)
        testScheduler.runCurrent()
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        finishHeldComputations(computeDispatcher)
        assertEquals(expectedContent(campaigns), store.state.value.content)
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算還沒完成時使用者要求重試，重新啟動計算 */
    @Test
    fun send_補算中要求重試_重新啟動計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = false))
        val campaigns = listOf(campaign, makeCampaign("B團"))
        publishCampaigns(campaigns)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(CampaignListIntent.RetryRequested)
        testScheduler.runCurrent()

        // Then
        assertEquals(2, computeDispatcher.heldCount)
        finishHeldComputations(computeDispatcher)
        assertEquals(expectedContent(campaigns), store.state.value.content)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns without a change
    /** 驗證計算進行中離開畫面而且沒有新內容時算完並顯示，回到畫面不再計算 */
    @Test
    fun results_計算中離開畫面且沒有新內容_算完並顯示() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        val campaigns = listOf(campaign, makeCampaign("B團"))
        publishCampaigns(campaigns)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = false))

        // When
        finishHeldComputations(computeDispatcher)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // Then
        assertEquals(expectedContent(campaigns), store.state.value.content)
        assertEquals(0, computeDispatcher.heldCount)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證計算進行中離開畫面後收到新開團時取消過時的計算，回到畫面以最新的內容補算 */
    @Test
    fun results_計算中離開畫面後收到新內容_取消計算並於回到畫面時補算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        publishCampaigns(listOf(campaign, makeCampaign("B團")))
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = false))

        // When
        val latest = listOf(campaign, makeCampaign("B團"), makeCampaign("C團"))
        publishCampaigns(latest)
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals(expectedContent(listOf(campaign)), store.state.value.content)

        // When
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals(expectedContent(latest), store.state.value.content)
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算失敗後保留原本的清單，下次畫面出現照常重新計算 */
    @Test
    fun results_補算失敗_下次畫面出現照常計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val reporter = RecordingFaultReporter()
        val store = openHeldStore(computeDispatcher, reporter)
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = false))
        val unreadableOrder = order.copy(chargedAmount = BigDecimal.parseString("1" + "0".repeat(38)))
        publishLedger(orderSource, campaignSource, listOf(unreadableOrder), listOf(campaign))
        testScheduler.runCurrent()
        store.send(CampaignListIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // When
        store.send(CampaignListIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        assertEquals(expectedContent(listOf(campaign)), store.state.value.content)
        assertEquals(listOf(StoreFaultKind.EFFECT_FAILED), reporter.faults.map { it.kind })
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: campaign-management / Relative day titles follow the recorded date
    /** 驗證跨午夜後沒有畫面出現或環境事件時，重新計算沿用原本記錄的時間 */
    @Test
    fun send_跨午夜後切換分組_沿用記錄的時間() = testList {
        // Given
        loadLedger(listOf(campaign))
        val recorded = clock.instant

        // When
        clock.instant = taipeiTime("2026-05-13T00:05:00")
        send(CampaignListIntent.GroupingSelected(CampaignGrouping.MONTH)) { copy(grouping = CampaignGrouping.MONTH) }

        // Then
        val monthly = expectedContent(listOf(campaign), grouping = CampaignGrouping.MONTH, now = recorded)
        receive(ListCalculated(monthly, taipeiCalendar)) { copy(content = monthly) }
    }

    /** 驗證跨午夜後畫面再次出現時改用目前時間 */
    @Test
    fun send_跨午夜後畫面再次出現_改用目前時間() = testList {
        // Given
        loadLedger(listOf(campaign))

        // When
        clock.instant = taipeiTime("2026-05-13T00:05:00")
        send(CampaignListIntent.ScreenAppeared) { copy(inputs = inputs.copy(referenceTime = null)) }

        // Then
        val refreshed = expectedContent(listOf(campaign))
        receive(ListCalculated(refreshed, taipeiCalendar)) {
            copy(content = refreshed, inputs = inputs.copy(referenceTime = clock.instant))
        }
        assertEquals(listOf(0, 0), listOf(orderSource, campaignSource).map { it.reloadCount })
    }

    // spectra-scenario: campaign-management / Titles refresh when the app returns to the foreground / returning after midnight
    /** 驗證跨午夜後回到前景，清單改記新的時間，兩個區段的日期成為它的昨天與前天 */
    @Test
    fun environment_跨午夜回到前景_區段日期成為記錄時間的昨天與前天() = runTest {
        // Given
        calendarSource.settings = taipeiCalendar.copy(timeZoneId = "UTC")
        clock.instant = Instant.parse("2026-05-12T10:00:00Z")
        val store = openStore(
            listOf(
                makeCampaign("今天團").copy(openDate = Instant.parse("2026-05-12T00:00:00Z")),
                makeCampaign("昨天團").copy(openDate = Instant.parse("2026-05-11T00:00:00Z")),
            ),
        )

        // When
        clock.instant = Instant.parse("2026-05-13T00:30:00Z")
        environment.send()
        testScheduler.runCurrent()

        // Then
        val content = store.state.value.content as CampaignListContent.Loaded
        assertEquals(clock.instant.toEpochMilliseconds(), content.referenceEpochMillis)
        assertEquals("UTC", content.timeZoneId)
        assertEquals(
            listOf("2026-05-12T00:00:00Z", "2026-05-11T00:00:00Z").map { Instant.parse(it).toEpochMilliseconds() },
            content.sections.map { it.title.dateEpochMillis },
        )
    }

    // spectra-scenario: campaign-management / Titles refresh when the day changes while the app stays in the foreground / midnight passes with the list on screen
    /** 驗證停在清單上跨午夜時，系統回報時間大幅改變後清單改記新的時間 */
    @Test
    fun environment_停在清單上跨午夜_改記新的時間() = runTest {
        // Given
        calendarSource.settings = taipeiCalendar.copy(timeZoneId = "UTC")
        clock.instant = Instant.parse("2026-05-12T23:50:00Z")
        val store = openStore(
            listOf(makeCampaign("A團").copy(openDate = Instant.parse("2026-05-12T00:00:00Z"))),
        )

        // When
        clock.instant = Instant.parse("2026-05-13T00:00:00Z")
        environment.send()
        testScheduler.runCurrent()

        // Then
        val content = store.state.value.content as CampaignListContent.Loaded
        assertEquals(clock.instant.toEpochMilliseconds(), content.referenceEpochMillis)
        assertEquals(
            listOf(Instant.parse("2026-05-12T00:00:00Z").toEpochMilliseconds()),
            content.sections.map { it.title.dateEpochMillis },
        )
    }

    /** 驗證狀態篩選與分組改變時重新計算 */
    @Test
    fun send_篩選與分組_重新計算() = testList {
        // Given
        val closed = makeCampaign("B團", CampaignStatus.CLOSED)
        val campaigns = listOf(campaign, closed)
        loadLedger(campaigns)

        // When
        send(CampaignListIntent.StatusFilterSelected(CampaignStatus.CLOSED)) {
            copy(statusFilter = CampaignStatus.CLOSED)
        }
        val filtered = expectedContent(campaigns, statusFilter = CampaignStatus.CLOSED)
        receive(ListCalculated(filtered, taipeiCalendar)) { copy(content = filtered) }
        send(CampaignListIntent.GroupingSelected(CampaignGrouping.MONTH)) { copy(grouping = CampaignGrouping.MONTH) }

        // Then
        val monthly = expectedContent(campaigns, CampaignStatus.CLOSED, CampaignGrouping.MONTH)
        receive(ListCalculated(monthly, taipeiCalendar)) { copy(content = monthly) }
    }

    /** 驗證新增、編輯與點選送出對應的目的地，開團不存在時沒有輸出 */
    @Test
    fun send_開啟開團_送出目的地() = testList {
        // Given
        loadLedger(listOf(campaign))

        // When / Then
        send(CampaignListIntent.CreateTapped)
        expectOutputs(CampaignListOutput.Navigate(Destination.CampaignForm(null)))
        send(CampaignListIntent.EditRequested(campaign.id))
        expectOutputs(CampaignListOutput.Navigate(Destination.CampaignForm(campaign.id)))
        send(CampaignListIntent.CampaignSelected(campaign.id))
        expectOutputs(CampaignListOutput.Navigate(Destination.CampaignDetail(campaign.id)))
        send(CampaignListIntent.EditRequested("missing"))
        send(CampaignListIntent.CampaignSelected("missing"))
        send(CampaignListIntent.DeleteRequested("missing"))
    }

    /** 驗證確認刪除後移除開團與事件，以資料庫移除的名稱通知父層，刪除中不能再要求刪除 */
    @Test
    fun send_確認刪除_刪除並移除事件() = testList {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團改名", "event-old"))
        loadLedger(listOf(campaign))
        requestDeletion()

        // When
        send(CampaignListIntent.DeleteConfirmed) {
            copy(deletionCandidate = null, inputs = inputs.copy(deletingIds = setOf(campaign.id)))
        }
        send(CampaignListIntent.DeleteConfirmed)
        send(CampaignListIntent.DeleteRequested(campaign.id))

        // Then
        receive(CampaignDeletionFinished(campaign.id, "A團改名", isEventRemoved = true)) {
            copy(inputs = inputs.copy(deletingIds = emptySet()))
        }
        expectOutputs(CampaignListOutput.CampaignDeleted("A團改名"))
        assertEquals(listOf("removeCampaign", "removeReminder"), edits.writes.map { it.first() })
        assertEquals(listOf(campaign.id), scheduler.removedCampaignIds)
    }

    /** 驗證開團在別處已經先刪除時結束刪除，不通知父層 */
    @Test
    fun send_確認刪除而別處已刪除_不通知父層() = testList {
        // Given
        edits.removeResult = PersistenceResult.Success(null)
        loadLedger(listOf(campaign))
        requestDeletion()

        // When
        send(CampaignListIntent.DeleteConfirmed) {
            copy(deletionCandidate = null, inputs = inputs.copy(deletingIds = setOf(campaign.id)))
        }

        // Then
        receive(CampaignDeletionFinished(campaign.id, name = null, isEventRemoved = true)) {
            copy(inputs = inputs.copy(deletingIds = emptySet()))
        }
        assertEquals(listOf("removeCampaign"), edits.writes.map { it.first() })
    }

    /** 驗證取消刪除不寫入 */
    @Test
    fun send_取消刪除_不寫入() = testList {
        // Given
        loadLedger(listOf(campaign))
        requestDeletion()

        // When
        send(CampaignListIntent.DeleteCancelled) { copy(deletionCandidate = null) }
        send(CampaignListIntent.DeleteConfirmed)

        // Then
        assertEquals(emptyList(), edits.writes)
    }

    // spectra-scenario: campaign-write-ordering / Failed delete leaves the campaign visible
    // spectra-scenario: campaign-write-ordering / Dismissal leaves no residue
    /** 驗證刪除沒有寫入成功時顯示通知，清單內容不變 */
    @Test
    fun send_刪除寫入失敗_顯示通知() = testList {
        // Given
        edits.removeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        loadLedger(listOf(campaign))
        requestDeletion()

        // When
        send(CampaignListIntent.DeleteConfirmed) {
            copy(deletionCandidate = null, inputs = inputs.copy(deletingIds = setOf(campaign.id)))
        }

        // Then
        receive(CampaignDeletionFailed(campaign.id)) {
            copy(notice = CampaignNotice.DELETE_FAILED, inputs = inputs.copy(deletingIds = emptySet()))
        }
        send(CampaignListIntent.NoticeDismissed) { copy(notice = null) }
    }

    // spectra-scenario: campaign-write-ordering / Calendar failure does not resurrect the campaign
    /** 驗證刪除後事件沒有移除成功時告知使用者 */
    @Test
    fun send_刪除後事件移除失敗_顯示通知() = testList {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團", "event-old"))
        scheduler.isRemovalSuccessful = false
        loadLedger(listOf(campaign))
        requestDeletion()

        // When
        send(CampaignListIntent.DeleteConfirmed) {
            copy(deletionCandidate = null, inputs = inputs.copy(deletingIds = setOf(campaign.id)))
        }

        // Then
        receive(CampaignDeletionFinished(campaign.id, "A團", isEventRemoved = false)) {
            copy(
                notice = CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED,
                inputs = inputs.copy(deletingIds = emptySet()),
            )
        }
        expectOutputs(CampaignListOutput.CampaignDeleted("A團"))
    }

    /** 驗證已有通知時又失敗，換成最新的一則；表單關閉後才顯示，使用者看到的是剛才操作的結果 */
    @Test
    fun send_已有通知又失敗_換成最新的一則() = testList {
        // Given
        loadLedger(listOf(campaign))
        send(AutoCloseFailed) { copy(notice = CampaignNotice.AUTO_CLOSE_FAILED) }

        // When / Then
        send(CampaignDeletionFailed(campaign.id)) { copy(notice = CampaignNotice.DELETE_FAILED) }
        send(ReminderNoticeReceived(campaign.id, CampaignNotice.REMINDER_CREATION_FAILED)) {
            copy(notice = CampaignNotice.REMINDER_CREATION_FAILED)
        }
        send(CampaignDeletionFinished(campaign.id, "A團", isEventRemoved = false)) {
            copy(notice = CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED)
        }
        expectOutputs(CampaignListOutput.CampaignDeleted("A團"))
    }

    /** 驗證成功提示和說明互不取代，同一種成功再次發生時序號不同，只有目前的提示顯示完才清除 */
    @Test
    fun send_提醒改好_提示到顯示完而且不取代說明() = testList {
        // Given
        loadLedger(listOf(campaign))
        send(ReminderNoticeReceived(campaign.id, CampaignNotice.REMINDER_CREATION_FAILED)) {
            copy(notice = CampaignNotice.REMINDER_CREATION_FAILED)
        }

        // When / Then
        send(ReminderChangeReceived(campaign.id, CampaignReminderChange.UPDATED)) {
            copy(
                reminderFeedback = CampaignReminderFeedback(1, CampaignReminderChange.UPDATED),
                inputs = inputs.copy(reminderFeedbackCampaignId = campaign.id, reminderFeedbackCount = 1),
            )
        }
        send(CampaignListIntent.NoticeDismissed) { copy(notice = null) }
        send(ReminderChangeReceived(campaign.id, CampaignReminderChange.UPDATED)) {
            copy(
                reminderFeedback = CampaignReminderFeedback(2, CampaignReminderChange.UPDATED),
                inputs = inputs.copy(reminderFeedbackCount = 2),
            )
        }
        send(CampaignListIntent.ReminderFeedbackShown(1))
        send(CampaignListIntent.ReminderFeedbackShown(2)) { copy(reminderFeedback = null) }
    }

    // spectra-scenario: campaign-calendar-reminder / A confirmation that is no longer true is withdrawn
    /** 驗證清單確認刪除同一個開團時收回還沒顯示完的成功提示，別的開團的提示留著 */
    @Test
    fun send_確認刪除開團_只收回它的成功提示() = testList {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團", eventIdentifier = null))
        loadLedger(listOf(campaign))
        send(ReminderChangeReceived("CMP-OTHER", CampaignReminderChange.ADDED)) {
            copy(
                reminderFeedback = CampaignReminderFeedback(1, CampaignReminderChange.ADDED),
                inputs = inputs.copy(reminderFeedbackCampaignId = "CMP-OTHER", reminderFeedbackCount = 1),
            )
        }
        requestDeletion()

        // When / Then
        send(CampaignListIntent.DeleteConfirmed) {
            copy(deletionCandidate = null, inputs = inputs.copy(deletingIds = setOf(campaign.id)))
        }
        receive(CampaignDeletionFinished(campaign.id, "A團", isEventRemoved = true)) {
            copy(inputs = inputs.copy(deletingIds = emptySet()))
        }
        expectOutputs(CampaignListOutput.CampaignDeleted("A團"))
        send(ReminderChangeReceived(campaign.id, CampaignReminderChange.ADDED)) {
            copy(
                reminderFeedback = CampaignReminderFeedback(2, CampaignReminderChange.ADDED),
                inputs = inputs.copy(reminderFeedbackCampaignId = campaign.id, reminderFeedbackCount = 2),
            )
        }
        requestDeletion()
        send(CampaignListIntent.DeleteConfirmed) {
            copy(
                deletionCandidate = null,
                reminderFeedback = null,
                inputs = inputs.copy(deletingIds = setOf(campaign.id)),
            )
        }
        receive(CampaignDeletionFinished(campaign.id, "A團", isEventRemoved = true)) {
            copy(inputs = inputs.copy(deletingIds = emptySet()))
        }
        expectOutputs(CampaignListOutput.CampaignDeleted("A團"))
    }

    /** 驗證同一個開團之後的提醒失敗時收回之前的成功提示，別的開團失敗時留著 */
    @Test
    fun send_之後的提醒失敗_只收回同一個開團的成功提示() = testList {
        // Given
        loadLedger(listOf(campaign))
        send(ReminderChangeReceived(campaign.id, CampaignReminderChange.ADDED)) {
            copy(
                reminderFeedback = CampaignReminderFeedback(1, CampaignReminderChange.ADDED),
                inputs = inputs.copy(reminderFeedbackCampaignId = campaign.id, reminderFeedbackCount = 1),
            )
        }

        // When / Then
        send(ReminderNoticeReceived("CMP-OTHER", CampaignNotice.REMINDER_CREATION_FAILED)) {
            copy(notice = CampaignNotice.REMINDER_CREATION_FAILED)
        }
        send(ReminderNoticeReceived(campaign.id, CampaignNotice.REMINDER_CREATION_FAILED)) {
            copy(reminderFeedback = null)
        }
    }

    // spectra-scenario: campaign-calendar-reminder / A confirmation that is no longer true is withdrawn
    /** 驗證開團從詳情或其他視窗刪除、帳本不再有它時收回成功提示，只是還沒讀到新開團時留著 */
    @Test
    fun reminder_開團從別處刪除_收回成功提示() = runTest {
        // Given
        val store = openStore(emptyList())
        edits.campaigns = listOf(campaign)
        reminderQueue.request(makeRequest(), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        publishLedger(orderSource, campaignSource, emptyList(), emptyList())
        testScheduler.runCurrent()
        val beforeReading = store.state.value.reminderFeedback
        publishLedger(orderSource, campaignSource, emptyList(), listOf(campaign))
        testScheduler.runCurrent()
        val afterReading = store.state.value.reminderFeedback
        publishLedger(orderSource, campaignSource, emptyList(), emptyList())
        testScheduler.runCurrent()

        // Then
        val feedback = CampaignReminderFeedback(1, CampaignReminderChange.ADDED)
        assertEquals(listOf(feedback, feedback), listOf(beforeReading, afterReading))
        assertNull(store.state.value.reminderFeedback)
    }

    /** 驗證詳情刪除開團後事件沒有移除成功時顯示通知 */
    @Test
    fun results_詳情回報事件移除失敗_顯示通知() = testList {
        // Given
        send(ListStarted)

        // When
        reminderQueue.reportReminderRemovalFailure(TEST_WINDOW)

        // Then
        receive(ReminderNoticeReceived(campaignId = null, CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED)) {
            copy(notice = CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED)
        }
    }

    // spectra-scenario: campaign-analytics-surfaces / A campaign past its closing date is closed once
    // spectra-scenario: campaign-management / Past close date transitions to closed
    // spectra-scenario: campaign-management / Close date today stays ongoing
    // spectra-scenario: campaign-management / Missing close date stays ongoing
    // spectra-scenario: campaign-management / Previously mis-closed campaign does not auto-revert
    /** 驗證第一次讀取時只有結單日已過的收單中開團改為停止收單 */
    @Test
    fun results_第一次讀取_只停止結單日已過的開團() = runTest {
        // Given
        val today = makeCampaign("今天團").copy(closeDate = taipeiTime("2026-05-12T00:00:00"))
        val closedToday = today.copy(id = "closed", name = "已停團", status = CampaignStatus.CLOSED)

        // When
        openStore(listOf(overdue, today, campaign, closedToday))

        // Then
        assertEquals(
            listOf(listOf<Any?>("saveCampaign", overdue.copy(status = CampaignStatus.CLOSED), overdue)),
            edits.writes,
        )
    }

    // spectra-scenario: campaign-management / A close date passes while the app stays open
    /** 驗證隔天回到前景時停止收單一次，同一天的事件與重新讀取不再評估 */
    @Test
    fun environment_隔天回到前景_停止收單一次() = runTest {
        // Given
        val today = makeCampaign("今天團").copy(closeDate = taipeiTime("2026-05-12T12:00:00"))
        openStore(listOf(today))
        assertEquals(emptyList(), edits.writes)

        // When
        clock.instant = taipeiTime("2026-05-13T09:00:00")
        environment.send()
        testScheduler.runCurrent()
        environment.send()
        testScheduler.runCurrent()
        publishLedger(orderSource, campaignSource, emptyList(), listOf(today))
        testScheduler.runCurrent()

        // Then
        assertEquals(
            listOf(listOf<Any?>("saveCampaign", today.copy(status = CampaignStatus.CLOSED), today)),
            edits.writes,
        )
    }

    // spectra-scenario: campaign-management / Setting an overdue campaign back to ongoing
    /** 驗證手動改回收單中之後，同一天回到前景仍維持收單中 */
    @Test
    fun environment_同一天回到前景_不再停止手動改回的開團() = runTest {
        // Given
        openStore(listOf(overdue))
        assertEquals(1, edits.writes.size)

        // When
        publishLedger(orderSource, campaignSource, emptyList(), listOf(overdue))
        testScheduler.runCurrent()
        environment.send()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, edits.writes.size)
    }

    /** 驗證同一天重新建立清單時不再評估 */
    @Test
    fun results_同一天另一個清單讀到_不重複評估() = runTest {
        // Given
        openStore(listOf(overdue))

        // When
        openStore(listOf(overdue))

        // Then
        assertEquals(1, edits.writes.size)
    }

    // spectra-scenario: shared-ledger-database / Automatic closing meets a newer change
    /** 驗證自動停止收單遇到別處修改時略過該開團繼續下一個，不顯示通知 */
    @Test
    fun results_自動停止收單衝突_略過且不顯示通知() = runTest {
        // Given
        edits.saveResult = PersistenceResult.Success(CampaignSaveOutcome.Conflict(current = null))

        // When
        val store = openStore(listOf(overdue, overdue.copy(id = "other", name = "另一團")))

        // Then
        assertEquals(2, edits.writes.size)
        assertNull(store.state.value.notice)
    }

    /** 驗證自動停止收單寫入失敗時停止並顯示通知 */
    @Test
    fun results_自動停止收單寫入失敗_顯示通知() = runTest {
        // Given
        edits.saveResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)

        // When
        val store = openStore(listOf(overdue, overdue.copy(id = "other", name = "另一團")))

        // Then
        assertEquals(1, edits.writes.size)
        assertEquals(CampaignNotice.AUTO_CLOSE_FAILED, store.state.value.notice)
    }

    /** 驗證自動停止收單前的讀取失敗時，當天下一次事件仍會評估 */
    @Test
    fun environment_評估前讀取失敗_下一次事件再評估() = runTest {
        // Given
        edits.readResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        openStore(listOf(overdue))

        // When
        edits.readResult = null
        environment.send()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, edits.writes.size)
    }

    /** 驗證自動停止收單在清單關閉後失敗時只記錄，不告知使用者 */
    @Test
    fun close_自動停止收單在關閉後失敗_只記錄() = runTest {
        // Given
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        edits.saveResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        val reporter = RecordingFaultReporter()
        val runtime = makeTestRuntime(reporter)
        val store = openStore(listOf(overdue), runtime)

        // When
        store.close()
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(0L, runtime.lateFailureCount.value)
        assertEquals(listOf(StoreFaultKind.LATE_COMMIT_FAILED), reporter.faults.map { it.kind })
    }

    /** 驗證確認刪除後同一輪關閉，仍刪除一次 */
    @Test
    fun close_送出後同一輪關閉_仍刪除一次() = runTest {
        // Given
        val store = openStore(listOf(campaign))
        store.send(CampaignListIntent.DeleteRequested(campaign.id))

        // When
        store.send(CampaignListIntent.DeleteConfirmed)
        store.send(CampaignListIntent.DeleteConfirmed)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(listOf<Any?>("removeCampaign", campaign.id)), edits.writes)
    }

    /** 驗證刪除在清單關閉後失敗時告知使用者一次 */
    @Test
    fun close_刪除在關閉後失敗_告知使用者一次() = runTest {
        // Given
        edits.removeResult = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        val runtime = makeTestRuntime()
        val store = openStore(listOf(campaign), runtime)
        store.send(CampaignListIntent.DeleteRequested(campaign.id))

        // When
        store.send(CampaignListIntent.DeleteConfirmed)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1L, runtime.lateFailureCount.value)
    }

    /** 驗證刪除在清單關閉後只有事件沒有移除時，仍計入要告知使用者的失敗 */
    @Test
    fun close_事件移除在關閉後失敗_計入要告知的失敗() = runTest {
        // Given
        edits.removeResult = PersistenceResult.Success(CampaignRemoval("A團", "event-old"))
        scheduler.isRemovalSuccessful = false
        val reporter = RecordingFaultReporter()
        val runtime = makeTestRuntime(reporter)
        val store = openStore(listOf(campaign), runtime)
        store.send(CampaignListIntent.DeleteRequested(campaign.id))

        // When
        store.send(CampaignListIntent.DeleteConfirmed)
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("removeCampaign", "removeReminder"), edits.writes.map { it.first() })
        assertEquals(1L, runtime.lateFailureCount.value)
        assertEquals(
            listOf(StoreFaultKind.LATE_COMMIT_FAILED to "CampaignListReducer：DELETE，ReminderRemovalFailed"),
            reporter.faults.map { it.kind to it.detail },
        )
    }

    // spectra-scenario: campaign-calendar-reminder / Interrupted rebuild leaves a resolvable link
    /** 驗證重建時舊事件沒有移除成功，連結指向新事件並顯示通知 */
    @Test
    fun reminder_重建時舊事件移除失敗_指向新事件並顯示通知() = runTest {
        // Given
        scheduler.isRemovalSuccessful = false
        val store = openStore(listOf(campaign))
        edits.reminderLinks[campaign.id] = oldLink

        // When
        reminderQueue.request(makeRequest().copy(previousName = "舊名"), TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignNotice.OLD_REMINDER_REMOVAL_FAILED, store.state.value.notice)
        assertNull(store.state.value.reminderFeedback)
        assertEquals("event-new", edits.reminderLinks[campaign.id]?.eventIdentifier)
    }

    // spectra-scenario: campaign-calendar-reminder / New campaign with intent set creates the reminder on save
    // spectra-scenario: campaign-calendar-reminder / Saving without changing the reminder
    /** 驗證提醒要求詢問權限後只建立一個事件並保存識別碼，同樣的要求再來不重建也不再提示 */
    @Test
    fun reminder_新增提醒_詢問權限後建立一次() = runTest {
        // Given
        scheduler.isAccessUndetermined = true
        val store = openStore(listOf(campaign))
        val request = makeRequest()

        // When
        reminderQueue.request(request, TEST_WINDOW)
        testScheduler.runCurrent()
        val feedback = CampaignReminderFeedback(1, CampaignReminderChange.ADDED)
        assertEquals(feedback, store.state.value.reminderFeedback)
        reminderQueue.request(request, TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(feedback, store.state.value.reminderFeedback)
        assertEquals(1, scheduler.accessRequestCount)
        assertEquals(1, scheduler.added.size)
        assertEquals(listOf("addReminder", "saveReminderLink"), edits.writes.map { it.first() })
        assertEquals("event-new", edits.reminderLinks[campaign.id]?.eventIdentifier)
    }

    // spectra-scenario: campaign-calendar-reminder / Access denied surfaces an alert
    /** 驗證權限被拒時顯示通知且不建立事件，選擇前往設定時開啟系統設定 */
    @Test
    fun reminder_權限被拒_顯示通知並可開啟設定() = runTest {
        // Given
        scheduler.accessResult = CalendarAccess.DENIED
        val store = openStore(listOf(campaign))

        // When
        reminderQueue.request(makeRequest(), TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignNotice.CALENDAR_ACCESS_DENIED, store.state.value.notice)
        assertNull(store.state.value.reminderFeedback)
        assertEquals(emptyList(), edits.writes)
        store.send(CampaignListIntent.OpenSettingsTapped)
        testScheduler.runCurrent()
        assertNull(store.state.value.notice)
        assertEquals(1, opener.openCount)
    }

    // spectra-scenario: campaign-calendar-reminder / Restricted access is distinguished from declined access
    // spectra-scenario: campaign-calendar-reminder / Granted access does not route to the denial path
    // spectra-scenario: campaign-calendar-reminder / Event save failure reports a creation failure
    /** 驗證權限受限制與建立失敗各自顯示原因 */
    @Test
    fun reminder_無法建立_顯示原因() = runTest {
        // Given
        val store = openStore(listOf(campaign))
        scheduler.accessResult = CalendarAccess.RESTRICTED

        // When / Then
        reminderQueue.request(makeRequest(), TEST_WINDOW)
        testScheduler.runCurrent()
        assertEquals(CampaignNotice.CALENDAR_ACCESS_RESTRICTED, store.state.value.notice)
        store.send(CampaignListIntent.NoticeDismissed)

        scheduler.accessResult = CalendarAccess.GRANTED
        scheduler.creation = CalendarReminderCreation.Failed
        reminderQueue.request(makeRequest(), TEST_WINDOW)
        testScheduler.runCurrent()
        assertEquals(CampaignNotice.REMINDER_CREATION_FAILED, store.state.value.notice)
        assertEquals(emptyMap(), edits.reminderLinks)
        assertEquals(listOf("addReminder"), edits.writes.map { it.first() })
    }

    /** 驗證沒有提醒也不需要提醒時不詢問權限 */
    @Test
    fun reminder_沒有提醒也不需要_不處理() = runTest {
        // Given
        val store = openStore(listOf(campaign))

        // When
        reminderQueue.request(makeRequest().copy(wantsReminder = false), TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertNull(store.state.value.reminderFeedback)
        assertEquals(0, scheduler.accessRequestCount)
        assertEquals(emptyList(), edits.writes)
    }

    // spectra-scenario: campaign-calendar-reminder / Clearing intent removes an existing reminder on save
    /** 驗證取消提醒時移除事件與識別碼，不詢問權限 */
    @Test
    fun reminder_移除提醒_不詢問權限() = runTest {
        // Given
        val store = openStore(listOf(campaign))
        edits.reminderLinks[campaign.id] = oldLink

        // When
        reminderQueue.request(makeRequest().copy(wantsReminder = false), TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(
            CampaignReminderChange.REMOVED,
            store.state.value.reminderFeedback
                ?.change,
        )
        assertEquals(0, scheduler.accessRequestCount)
        assertEquals(listOf("removeReminder", "removeReminderLink"), edits.writes.map { it.first() })
        assertEquals(listOf("event-old"), scheduler.removed)
        assertEquals(listOf(campaign.id), scheduler.removedCampaignIds)
        assertEquals(emptyMap(), edits.reminderLinks)
    }

    // spectra-scenario: campaign-calendar-reminder / Changing name or timestamp rebuilds an existing reminder on save
    /** 驗證改名時建立新事件、保存識別碼後移除舊事件 */
    @Test
    fun reminder_改名_重建提醒() = runTest {
        // Given
        val store = openStore(listOf(campaign))
        edits.reminderLinks[campaign.id] = oldLink

        // When
        reminderQueue.request(makeRequest().copy(previousName = "舊名"), TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(
            CampaignReminderChange.UPDATED,
            store.state.value.reminderFeedback
                ?.change,
        )
        assertEquals(listOf("addReminder", "saveReminderLink", "removeReminder"), edits.writes.map { it.first() })
        assertEquals(listOf("event-old"), scheduler.removed)
    }

    // spectra-scenario: campaign-calendar-reminder / A failed new event keeps the old reminder
    // spectra-scenario: campaign-calendar-reminder / No writable calendar is not a permission message
    /** 驗證重建時新事件沒有建立成功，保留舊事件與舊識別碼並顯示原因 */
    @Test
    fun reminder_重建時沒有可寫入的行事曆_保留舊提醒() = runTest {
        // Given
        scheduler.creation = CalendarReminderCreation.NoWritableCalendar
        val store = openStore(listOf(campaign))
        edits.reminderLinks[campaign.id] = oldLink

        // When
        val later = makeRequest().copy(reminderEpochMillis = millis("2026-05-18T09:00:00"))
        reminderQueue.request(later, TEST_WINDOW)
        testScheduler.runCurrent()

        // Then
        assertEquals(CampaignNotice.CALENDAR_UNAVAILABLE, store.state.value.notice)
        assertEquals(oldLink, edits.reminderLinks[campaign.id])
        assertEquals(listOf("addReminder"), edits.writes.map { it.first() })
        assertEquals(emptyList(), scheduler.removed)
    }

    /** 驗證同一開團的提醒處理中收到新要求時，完成後才處理，不留下重複的事件 */
    @Test
    fun reminder_處理中收到新要求_完成後才重建() = runTest {
        // Given
        openStore(listOf(campaign))
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        reminderQueue.request(makeRequest(), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        val later = makeRequest().copy(reminderEpochMillis = millis("2026-05-18T09:00:00"))
        reminderQueue.request(later, TEST_WINDOW)
        testScheduler.runCurrent()
        assertEquals(1, scheduler.added.size)
        scheduler.creation = CalendarReminderCreation.Created("event-later")
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(campaign.id, campaign.id), scheduler.added.map { it.campaignId })
        assertEquals(listOf("event-new"), scheduler.removed)
        assertEquals(listOf(campaign.id), scheduler.removedCampaignIds)
        assertEquals("event-later", edits.reminderLinks[campaign.id]?.eventIdentifier)
    }

    /** 驗證處理中先收到改名、再收到沒有改名的要求時，依改名重建一次 */
    @Test
    fun reminder_處理中先改名再存一次_依改名重建一次() = runTest {
        // Given
        openStore(listOf(campaign))
        val gate = CompletableDeferred<Unit>()
        edits.beforeReturn = { gate.await() }
        reminderQueue.request(makeRequest(), TEST_WINDOW)
        testScheduler.runCurrent()

        // When
        edits.campaigns = listOf(campaign.copy(name = "新名"))
        reminderQueue.request(makeRequest().copy(campaignName = "新名"), TEST_WINDOW)
        reminderQueue.request(makeRequest().copy(campaignName = "新名", previousName = "新名"), TEST_WINDOW)
        scheduler.creation = CalendarReminderCreation.Created("event-renamed")
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("A團", "新名"), scheduler.added.map { it.campaignName })
        assertEquals(listOf("event-new"), scheduler.removed)
        assertEquals("event-renamed", edits.reminderLinks[campaign.id]?.eventIdentifier)
    }

    /**
     * 開團 A團 要提醒的要求
     *
     * @return 沒有改名、提醒時間是 2026-05-19 09:00 的要求
     */
    private fun makeRequest(): CampaignReminderRequest = CampaignReminderRequest(
        campaignId = campaign.id,
        campaignName = "A團",
        previousName = "A團",
        wantsReminder = true,
        reminderEpochMillis = oldLink.reminderTimestamp.toEpochMilliseconds(),
    )

    /**
     * 台北時間的毫秒
     *
     * @param localDateTime 不含時差的時間
     * @return Unix 毫秒
     */
    private fun millis(localDateTime: String): Long = taipeiTime(localDateTime).toEpochMilliseconds()

    /**
     * 計算清單內容
     *
     * @param campaigns 全部開團
     * @param statusFilter 狀態篩選
     * @param grouping 分組單位
     * @param now 區段標題依據的時間
     * @param orders 全部訂單；讀取失敗時為 `null`
     * @return 預期的內容
     */
    private fun expectedContent(
        campaigns: List<Campaign>,
        statusFilter: CampaignStatus? = null,
        grouping: CampaignGrouping = CampaignGrouping.DAY,
        now: Instant = clock.instant,
        orders: List<LedgerOrder>? = emptyList(),
    ): CampaignListContent.Loaded = expectedContent(CampaignLedger(campaigns, orders), statusFilter, grouping, now)

    /**
     * 由讀到的帳本計算清單內容
     *
     * @param ledger 開團與訂單
     * @param statusFilter 狀態篩選
     * @param grouping 分組單位
     * @param now 區段標題依據的時間
     * @return 預期的內容
     */
    private fun expectedContent(
        ledger: CampaignLedger,
        statusFilter: CampaignStatus? = null,
        grouping: CampaignGrouping = CampaignGrouping.DAY,
        now: Instant = clock.instant,
    ): CampaignListContent.Loaded = calculateCampaignList(
        ledger = ledger,
        statusFilter = statusFilter,
        grouping = grouping,
        moment = LedgerMoment(now, taipeiCalendar, checkNotNull(LedgerCalendar.from("Asia/Taipei", 1))),
        collator = collator,
    )

    /**
     * 清單的每一列
     *
     * @param content 清單內容
     * @return 依顯示順序排列的列
     */
    private fun items(content: CampaignListContent.Loaded): List<CampaignListItem> =
        content.sections.flatMap { it.subgroups }.flatMap { it.campaigns }

    /**
     * 清單每一列的應收金額
     *
     * @param content 清單內容
     * @return 依顯示順序排列的金額；沒有彙總的列為 `null`
     */
    private fun receivables(content: CampaignListContent.Loaded): List<String?> =
        items(content).map { it.figures?.receivables }

    /**
     * 開始讀取帳本並說明到清單算好為止
     *
     * @param campaigns 讀到的開團，不可以有要停止收單的
     * @param orders 讀到的訂單
     * @return Store 收到的內容
     */
    private fun ListTester.loadLedger(
        campaigns: List<Campaign>,
        orders: List<LedgerOrder> = emptyList(),
    ): CampaignLedger {
        edits.campaigns = campaigns
        val ledger = CampaignLedger(campaigns, orders)
        val content = expectedContent(ledger)
        send(ListStarted)
        publishLedger(orderSource, campaignSource, orders, campaigns)
        receive(ListLedgerReceived(ledger)) { copy(inputs = inputs.copy(ledger = ledger)) }
        receive(AutoCloseFinished)
        receive(ListCalculated(content, taipeiCalendar)) {
            copy(
                content = content,
                inputs = inputs.copy(calendarSettings = taipeiCalendar, referenceTime = clock.instant),
            )
        }
        return ledger
    }

    /**
     * 兩個查詢以同一個新的變更序號讀完，只有訂單讀取失敗
     *
     * @param campaigns 讀到的開團
     * @param last 上一次讀到的內容；從來沒有讀到過時為 `null`
     * @return Store 應該收到的內容
     */
    private fun publishOrderFailure(campaigns: List<Campaign>, last: CampaignLedger? = null): CampaignLedger {
        val changeSequence = maxOf(orderSource.nextSequence, campaignSource.nextSequence)
        orderSource.fail(changeSequence = changeSequence)
        campaignSource.succeed(campaigns, changeSequence)
        return last?.withFailedOrders(campaigns) ?: CampaignLedger(campaigns, orders = null)
    }

    /** 要求刪除 [campaign] */
    private fun ListTester.requestDeletion() {
        send(CampaignListIntent.DeleteRequested(campaign.id)) {
            copy(deletionCandidate = CampaignDeletionCandidate(campaign.id, "A團"))
        }
    }

    /**
     * 受測的 reducer，並建立它使用的 [reminderQueue]
     *
     * @return 新的 reducer
     */
    private fun TestScope.makeReducer(): CampaignListReducer {
        reminderQueue = makeReminderQueue(edits, scheduler)
        return CampaignListReducer(
            windowId = TEST_WINDOW,
            edits = edits,
            orders = orderSource,
            campaigns = campaignSource,
            settingsOpener = opener,
            schedule = schedule,
            reminderQueue = reminderQueue,
            environmentEvents = AppEnvironmentEventBus(environment, backgroundScope),
            clock = clock,
            calendarSource = calendarSource,
            nameCollator = collator,
        )
    }

    /**
     * 建立已經讀到帳本的 Store，並建立它使用的 [reminderQueue]
     *
     * @param campaigns 讀到的開團
     * @param runtime 執行環境
     * @return 新的 Store
     */
    private fun TestScope.openStore(
        campaigns: List<Campaign>,
        runtime: StoreRuntime = makeTestRuntime(),
    ): Store<CampaignListState, CampaignListIntent, CampaignListOutput> {
        edits.campaigns = campaigns
        reminderQueue = makeReminderQueue(edits, scheduler, runtime)
        val store = makeCampaignListStore(
            runtime = runtime,
            windowId = TEST_WINDOW,
            edits = edits,
            orders = orderSource,
            campaigns = campaignSource,
            settingsOpener = opener,
            schedule = schedule,
            reminderQueue = reminderQueue,
            environmentEvents = AppEnvironmentEventBus(environment, backgroundScope),
            clock = clock,
            calendarSource = calendarSource,
            nameCollator = collator,
        )
        testScheduler.runCurrent()
        publishLedger(orderSource, campaignSource, emptyList(), campaigns)
        testScheduler.runCurrent()
        return store
    }

    /**
     * 建立已經顯示只有 [campaign] 的清單的 Store，之後的計算停在完成之前
     *
     * @param computeDispatcher 暫停計算的派送器
     * @param reporter 記錄錯誤的物件
     * @return 所在分頁在畫面上的 Store
     */
    private fun TestScope.openHeldStore(
        computeDispatcher: HeldDispatcher,
        reporter: RecordingFaultReporter = RecordingFaultReporter(),
    ): Store<CampaignListState, CampaignListIntent, CampaignListOutput> {
        val runtime = makeTestRuntime(reporter, computeDispatcher = computeDispatcher)
        val store = openStore(listOf(campaign), runtime)
        finishHeldComputations(computeDispatcher)
        return store
    }

    /**
     * 帳本改成指定的開團、沒有訂單，並處理到計算啟動
     *
     * @param campaigns 全部開團
     */
    private fun TestScope.publishCampaigns(campaigns: List<Campaign>) {
        publishLedger(orderSource, campaignSource, emptyList(), campaigns)
        testScheduler.runCurrent()
    }

    /**
     * 以 `StoreTester` 執行清單測試，結束時三個訂閱還在
     *
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testList(body: suspend ListTester.() -> Unit): TestResult = testStore(
        makeReducer = { makeReducer() },
        runningEffects = setOf<EffectKey>(
            CampaignListEffectKey.OBSERVE_LEDGER,
            CampaignListEffectKey.OBSERVE_ENVIRONMENT,
            CampaignListEffectKey.OBSERVE_REMINDERS,
        ),
        body = body,
    )
}
