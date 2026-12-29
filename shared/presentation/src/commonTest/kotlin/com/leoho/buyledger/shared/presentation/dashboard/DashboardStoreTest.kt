@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.dashboard

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvent
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.domain.activeOrderCount
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.HeldDispatcher
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.ResidentTabActivity
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.finishHeldComputations
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.settings.FakePreferenceStorage
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import com.leoho.buyledger.shared.presentation.statistics.AdjustableClock
import com.leoho.buyledger.shared.presentation.statistics.ControlledEnvironmentEvents
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.makeLedgerOrder
import com.leoho.buyledger.shared.presentation.statistics.publishLedger
import com.leoho.buyledger.shared.presentation.statistics.publishOrderFailure
import com.leoho.buyledger.shared.presentation.statistics.taipeiCalendar
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試總覽頁的 Store：讀取、計算、日期與曆法、月目標、失敗、重試與輸出 */
class DashboardStoreTest {

    /** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 由測試送出結果的訂單查詢；每個測試各有一個 */
    private val orderSource = FakeLedgerQuerySource<List<LedgerOrder>>()

    /** 由測試送出結果的開團查詢 */
    private val campaignSource = FakeLedgerQuerySource<List<Campaign>>()

    /** 保存月目標的地方 */
    private val storage = FakePreferenceStorage()

    /** 由測試送出的環境事件 */
    private val environment = ControlledEnvironmentEvents()

    /** 現在時間，一開始是台北的 2026-05-12 10:00 */
    private val clock = AdjustableClock(taipeiTime("2026-05-12T10:00:00"))

    /** 裝置的曆法設定，一開始是台北 */
    private val calendarSource = AdjustableCalendarSource()

    /** 5 月的訂單，收款 1000 元 */
    private val mayOrder = makeLedgerOrder(id = "1", chargedAmount = "1000", date = taipeiTime("2026-05-03T12:00:00"))

    /** 只有 [mayOrder]、沒有設定月目標時的統計 */
    private val mayOverview = DashboardContent.Overview(
        calculatedAtEpochMillis = taipeiTime("2026-05-12T10:00:00").toEpochMilliseconds(),
        timeZoneId = "Asia/Taipei",
        month = makeMonth(revenue = "1000", orderCount = 1),
        activeOrderCount = 1,
        goal = null,
        profitTrend = makeTrend(0 to 1000.0),
        ongoingCampaigns = emptyList(),
        recentOrders = listOf(makeRecentItem(mayOrder)),
    )

    // spectra-scenario: analytics-trend-comparison / No figures are shown before the first computation has finished
    // spectra-scenario: analytics-trend-comparison / No figures are shown before the first computation has finished / what each screen shows
    /** 驗證開始讀取後、查詢還沒有結果時是載入中，而且兩個查詢都已經訂閱 */
    @Test
    fun send_開始讀取後還沒有結果_維持載入中() = testDashboard {
        // Given / When
        send(Started)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, orderSource.subscriberCount)
        assertEquals(1, campaignSource.subscriberCount)
    }

    /** 驗證讀到的訂單是空的時顯示首次使用的內容 */
    @Test
    fun results_沒有訂單_顯示首次使用的內容() = testDashboard {
        // Given
        send(Started)

        // When / Then
        receiveNoOrders()
    }

    // spectra-scenario: analytics-trend-comparison / Overview month figures follow the recorded date
    // spectra-scenario: analytics-trend-comparison / Overview month figures follow the recorded date / one order in each month
    /** 驗證本月與上月各一筆訂單時，金額與筆數只計本月，成長率和上月比較 */
    @Test
    fun results_本月與上月各一筆訂單_只計本月並和上月比較() = testDashboard {
        // Given
        val aprilOrder = makeLedgerOrder(id = "2", chargedAmount = "800", date = taipeiTime("2026-04-20T12:00:00"))
        send(Started)

        // When
        receiveLedger(listOf(mayOrder, aprilOrder))

        // Then
        receiveOverview(
            mayOverview.copy(
                month = makeMonth(revenue = "1000", orderCount = 1, change = "0.25", marginChange = "0"),
                activeOrderCount = 2,
                profitTrend = makeTrend(1 to 800.0, 0 to 1000.0),
                recentOrders = listOf(makeRecentItem(mayOrder), makeRecentItem(aprilOrder)),
            ),
        )
    }

    /** 驗證最近的訂單由新到舊最多四筆，帶有列需要的內容；已取消的訂單列出但不計入金額 */
    @Test
    fun results_五筆訂單_最近的訂單列出四筆() = testDashboard {
        // Given
        val itemOrder = makeLedgerOrder(
            id = "5",
            chargedAmount = "300",
            date = taipeiTime("2026-05-11T12:00:00"),
            status = OrderStatus.CANCELLED,
            categories = listOf("吊飾", ""),
        ).copy(
            items = listOf(LedgerOrderItem(id = "item", name = "娃娃", quantity = 2, unitPrice = BigDecimal.ONE)),
            itemCost = BigDecimal.fromInt(100),
        )
        val laterOrders = (4..6).map { day ->
            makeLedgerOrder(id = "$day-day", chargedAmount = "100", date = taipeiTime("2026-05-0${day}T12:00:00"))
        }
        send(Started)

        // When
        receiveLedger(listOf(mayOrder) + laterOrders + itemOrder)

        // Then
        receiveOverview(
            mayOverview.copy(
                month = makeMonth(revenue = "1300", orderCount = 4),
                activeOrderCount = 4,
                profitTrend = makeTrend(0 to 1300.0),
                recentOrders = listOf(
                    RecentOrderItem(
                        id = "5",
                        customerName = "Amy",
                        status = OrderStatus.CANCELLED,
                        orderedAtEpochMillis = taipeiTime("2026-05-11T12:00:00").toEpochMilliseconds(),
                        itemSummary = "娃娃 x2",
                        categories = listOf("吊飾", ""),
                        revenue = "300",
                        profit = "200",
                    ),
                ) + laterOrders.reversed().map { makeRecentItem(it) },
            ),
        )
    }

    // spectra-scenario: analytics-trend-comparison / Figures follow data changes
    // spectra-scenario: analytics-trend-comparison / Figures follow data changes / a new order in the current month
    /** 驗證顯示統計時收到變更後的訂單，直接換成新的統計，中間不回到載入中 */
    @Test
    fun results_顯示中新增本月訂單_直接換成新的統計() = testDashboard {
        // Given
        val addedOrder = makeLedgerOrder(id = "2", chargedAmount = "500", date = taipeiTime("2026-05-10T12:00:00"))
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)

        // When
        receiveLedger(listOf(mayOrder, addedOrder))

        // Then
        receiveOverview(
            mayOverview.copy(
                month = makeMonth(revenue = "1500", orderCount = 2),
                activeOrderCount = 2,
                profitTrend = makeTrend(0 to 1500.0),
                recentOrders = listOf(makeRecentItem(addedOrder), makeRecentItem(mayOrder)),
            ),
        )
    }

    // spectra-scenario: campaign-analytics-surfaces / Card lists ongoing campaigns
    // spectra-scenario: condition-readability / Existing feature flows remain unchanged
    /** 驗證只列出進行中的開團並保持清單順序，彙總訂單數、應收、已收與到貨；沒有訂單的開團也列出 */
    @Test
    fun results_混合狀態的開團_依清單順序彙總進行中的開團() = testDashboard {
        // Given
        val arrivedOrder = mayOrder.copy(
            status = OrderStatus.ARRIVED,
            campaignNames = listOf("B團"),
            paymentReceiptStatus = PaymentReceiptStatus.RECEIVED,
        )
        val pendingOrder = makeLedgerOrder(
            id = "2",
            chargedAmount = "3000",
            date = taipeiTime("2026-05-02T12:00:00"),
            campaignNames = listOf("B團", "已結單團"),
        )
        val campaigns = listOf(
            makeCampaign("B團"),
            makeCampaign("已結單團", status = CampaignStatus.CLOSED),
            makeCampaign("A團"),
        )
        val overview = mayOverview.copy(
            month = makeMonth(revenue = "4000", orderCount = 2),
            activeOrderCount = 2,
            profitTrend = makeTrend(0 to 4000.0),
            recentOrders = listOf(makeRecentItem(arrivedOrder), makeRecentItem(pendingOrder)),
        )
        val orders = listOf(arrivedOrder, pendingOrder)
        send(Started)
        receiveLedger(orders)
        receiveOverview(overview)

        // When
        receiveLedger(orders, campaigns)

        // Then
        receiveOverview(
            overview.copy(
                ongoingCampaigns = listOf(
                    OngoingCampaignItem(
                        id = "B團-id",
                        name = "B團",
                        orderCount = 2,
                        receivables = "4000",
                        receivedAmount = "1000",
                        receivedRatio = 0.25,
                        arrivedCount = 1,
                        activeCount = 2,
                        deliveryRatio = 0.5,
                    ),
                    makeEmptyCampaignItem("A團"),
                ),
            ),
        )
    }

    // spectra-scenario: campaign-analytics-surfaces / Card hidden when none ongoing
    /** 驗證沒有進行中的開團時清單是空的 */
    @Test
    fun results_只有已結單的開團_開團清單是空的() = testDashboard {
        // Given
        val orders = listOf(mayOrder)
        send(Started)
        receiveLedger(orders)
        receiveOverview(mayOverview)

        // When
        receiveLedger(orders, listOf(makeCampaign("A團", status = CampaignStatus.CLOSED)))

        // Then
        receiveOverview(mayOverview)
    }

    /** 驗證訂單還沒讀到、已經讀到進行中的開團時仍是載入中，不回報任何內容 */
    @Test
    fun results_只讀到開團_維持載入中() = testDashboard {
        // Given
        send(Started)

        // When
        campaignSource.succeed(listOf(makeCampaign("A團")))

        // Then
        // 回報任何意圖時，結束時的檢查會失敗
        testScope.testScheduler.runCurrent()
    }

    /** 驗證開團改名時只有訂單讀完不計算，開團追上後只計算一次，而且用的是兩份新內容 */
    @Test
    fun results_訂單先讀到新的序號_開團追上後以新的兩份內容計算一次() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder.copy(campaignNames = listOf("A團"))), listOf(makeCampaign("A團")))
        receiveOverview(mayOverview.copy(ongoingCampaigns = listOf(makePendingCampaignItem("A團"))))
        val renamedOrders = listOf(mayOrder.copy(campaignNames = listOf("B團")))
        val renamedCampaigns = listOf(makeCampaign("B團"))

        // When
        orderSource.succeed(renamedOrders, changeSequence = 1)
        testScope.testScheduler.runCurrent()
        campaignSource.succeed(renamedCampaigns, changeSequence = 1)

        // Then
        expectLedger(renamedOrders, renamedCampaigns)
        receiveOverview(mayOverview.copy(ongoingCampaigns = listOf(makePendingCampaignItem("B團"))))
    }

    /** 驗證第一次讀取開團就失敗時訂單的統計照常顯示，畫面再次出現時兩個查詢都重新讀取 */
    @Test
    fun results_開團讀取失敗_統計照常顯示而且再次出現時重新讀取() = testDashboard {
        // Given
        val orders = listOf(mayOrder)
        send(Started)
        orderSource.succeed(orders, changeSequence = 0)
        campaignSource.fail(changeSequence = 0)
        expectLedger(orders, isCampaignReadFailed = true)
        expectReadFault("campaigns，DatabaseUnavailable")
        receiveOverview(mayOverview)

        // When
        send(DashboardIntent.ScreenAppeared) { copy(inputs = inputs.copy(isReloadNeeded = false)) }
        receiveOverview(mayOverview)

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
        val campaigns = listOf(makeCampaign("A團"))
        campaignSource.succeed(campaigns, changeSequence = 0)
        expectLedger(orders, campaigns)
        receiveOverview(mayOverview.copy(ongoingCampaigns = listOf(makeEmptyCampaignItem("A團"))))
    }

    /** 驗證讀到過開團之後再讀取失敗時，以新的訂單搭配上一次讀到的開團計算 */
    @Test
    fun results_讀到開團後又讀取失敗_沿用上一次的開團() = testDashboard {
        // Given
        val campaigns = listOf(makeCampaign("A團"))
        send(Started)
        receiveLedger(listOf(mayOrder), campaigns)
        receiveOverview(mayOverview.copy(ongoingCampaigns = listOf(makeEmptyCampaignItem("A團"))))
        val orders = listOf(mayOrder.copy(campaignNames = listOf("A團")))

        // When
        orderSource.succeed(orders, changeSequence = 1)
        campaignSource.fail(changeSequence = 1)

        // Then
        expectLedger(orders, campaigns, isCampaignReadFailed = true)
        expectReadFault("campaigns，DatabaseUnavailable")
        receiveOverview(mayOverview.copy(ongoingCampaigns = listOf(makePendingCampaignItem("A團"))))
    }

    /** 驗證兩個查詢序號不同時讀取失敗不回報意圖，但每一份失敗都記錄一次 */
    @Test
    fun results_序號不同的讀取失敗_只記錄不回報意圖() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)

        // When
        orderSource.fail(changeSequence = 1)
        testScope.testScheduler.runCurrent()
        campaignSource.fail(changeSequence = 2)

        // Then
        expectReadFault("orders，DatabaseUnavailable")
        expectReadFault("campaigns，DatabaseUnavailable")
    }

    /** 驗證第一次讀取就失敗時顯示讀取失敗，不是首次使用的內容 */
    @Test
    fun results_第一次讀取失敗_顯示讀取失敗() = testDashboard {
        // Given
        send(Started)

        // When / Then
        failFirstLoad()
    }

    /** 驗證顯示統計時重新讀取失敗，保留原本的統計 */
    @Test
    fun results_顯示統計時重新讀取失敗_保留統計() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)

        // When / Then
        failReload()
    }

    /** 驗證已經有統計時訂單重讀失敗，畫面再次出現時兩個查詢都重新讀取，讀到後換成新的統計 */
    @Test
    fun send_顯示統計時訂單重讀失敗後畫面再次出現_兩個查詢都重新讀取() = testDashboard {
        // Given
        val addedOrder = makeLedgerOrder(id = "2", chargedAmount = "500", date = taipeiTime("2026-05-10T12:00:00"))
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)
        failReload()

        // When
        send(DashboardIntent.ScreenAppeared) { copy(inputs = inputs.copy(isReloadNeeded = false)) }
        receiveOverview(mayOverview)

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
        receiveLedger(listOf(mayOrder, addedOrder))
        receiveOverview(
            mayOverview.copy(
                month = makeMonth(revenue = "1500", orderCount = 2),
                activeOrderCount = 2,
                profitTrend = makeTrend(0 to 1500.0),
                recentOrders = listOf(makeRecentItem(addedOrder), makeRecentItem(mayOrder)),
            ),
        )
    }

    /** 驗證訂單讀取失敗後重試，開團先讀完時維持載入中，不會拿舊的訂單失敗換回讀取失敗 */
    @Test
    fun results_重試時開團先讀完_維持載入中() = testDashboard {
        // Given
        send(Started)
        failFirstLoad()
        send(DashboardIntent.RetryRequested) { reloading() }
        val campaigns = listOf(makeCampaign("A團"))

        // When
        campaignSource.succeed(campaigns, changeSequence = 0)
        testScope.testScheduler.runCurrent()

        // Then
        val orders = listOf(mayOrder)
        orderSource.succeed(orders, changeSequence = 0)
        expectLedger(orders, campaigns)
        receiveOverview(mayOverview.copy(ongoingCampaigns = listOf(makeEmptyCampaignItem("A團"))))
    }

    /** 驗證顯示首次使用的內容時重新讀取失敗，保留原本的內容 */
    @Test
    fun results_顯示首次使用時重新讀取失敗_保留內容() = testDashboard {
        // Given
        send(Started)
        receiveNoOrders()

        // When / Then
        failReload()
    }

    /** 驗證讀取失敗的紀錄只有查詢名稱與失敗的種類，沒有客戶名稱與金額 */
    @Test
    fun results_讀取失敗_紀錄只有失敗的種類() = testDashboard {
        // Given
        send(Started)

        // When
        publishOrderFailure(
            orderSource,
            campaignSource,
            PersistenceFailure.DataCorruption(entity = "order", identifier = "Amy", field = "300"),
        )
        receive(DashboardLoadFailed) {
            copy(content = DashboardContent.Failed, inputs = inputs.copy(isReloadNeeded = true))
        }

        // Then
        expectReadFault("orders，DataCorruption")
    }

    // spectra-scenario: analytics-trend-comparison / A retry reads the orders again and uses the date of the retry
    // spectra-scenario: analytics-trend-comparison / A retry reads the orders again and uses the date of the retry / retrying the next morning
    // spectra-scenario: honest-state-feedback / Retry restores normal content
    // spectra-scenario: app-settings / A dashboard refresh does not re-read settings
    /** 驗證隔天早上重試時回到載入中並重新讀取訂單，偏好不重讀，讀到後以重試當時的日期計算 */
    @Test
    fun send_讀取失敗後隔天重試_重新讀取並以當時的日期計算() = testDashboard {
        // Given
        send(Started)
        failFirstLoad()
        clock.instant = taipeiTime("2026-05-13T09:00:00")

        // When
        send(DashboardIntent.RetryRequested) { reloading() }
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
        receiveLedger(listOf(mayOrder))
        receiveOverview(
            mayOverview.copy(calculatedAtEpochMillis = taipeiTime("2026-05-13T09:00:00").toEpochMilliseconds()),
        )
        assertEquals(1, storage.readKeys.count { it == PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY })
    }

    // spectra-scenario: honest-state-feedback / Repeated failure does not loop
    /** 驗證重試後又失敗時顯示讀取失敗，不自己再讀一次 */
    @Test
    fun send_重試後又失敗_顯示讀取失敗而且不自動重試() = testDashboard {
        // Given
        send(Started)
        failFirstLoad()
        send(DashboardIntent.RetryRequested) { reloading() }

        // When
        failFirstLoad()

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
    }

    /** 驗證讀取失敗後切換分頁再回來時重新讀取而且沒有輸出，和重試相同 */
    @Test
    fun send_讀取失敗後畫面再次出現_重新讀取而且沒有輸出() = testDashboard {
        // Given
        send(Started)
        failFirstLoad()

        // When
        send(DashboardIntent.ScreenAppeared) { reloading() }
        testScope.testScheduler.runCurrent()

        // Then
        expectOutputs()
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
    }

    // spectra-scenario: app-lock / Switching between the lock screen and the content keeps a load in progress
    // spectra-scenario: app-lock / Locking in the background and unlocking keeps a load in progress
    /** 驗證還沒讀到訂單時畫面出現不重複要求讀取，也沒有輸出 */
    @Test
    fun send_第一次讀取中畫面出現_不重複讀取也沒有輸出() = testDashboard {
        // Given
        send(Started)

        // When
        send(DashboardIntent.ScreenAppeared)
        testScope.testScheduler.runCurrent()

        // Then
        expectOutputs()
        assertEquals(0, orderSource.reloadCount)
        assertEquals(0, campaignSource.reloadCount)
    }

    /** 驗證顯示統計時畫面再次出現，以當時的時間重新計算，不必重新讀取 */
    @Test
    fun send_顯示統計時畫面再次出現_以當時的時間重新計算() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)
        clock.instant = taipeiTime("2026-05-12T18:00:00")

        // When
        send(DashboardIntent.ScreenAppeared)

        // Then
        receiveOverview(
            mayOverview.copy(calculatedAtEpochMillis = taipeiTime("2026-05-12T18:00:00").toEpochMilliseconds()),
        )
        assertEquals(0, orderSource.reloadCount)
        assertEquals(0, campaignSource.reloadCount)
    }

    // spectra-scenario: shared-presentation-store / Returning to the app on a new day
    // spectra-scenario: analytics-trend-comparison / Figures move to the new month when the app returns to the foreground
    // spectra-scenario: analytics-trend-comparison / Figures move to the new month when the app returns to the foreground / returning after the month ends
    /** 驗證月底的統計在隔月回到前景時改為新月份，原本的訂單改計入上月 */
    @Test
    fun events_跨月後回到前景_改為新月份的統計() = testDashboard {
        // Given
        val lastDayOrder = makeLedgerOrder(id = "1", chargedAmount = "1000", date = taipeiTime("2026-05-31T12:00:00"))
        val overview = mayOverview.copy(
            calculatedAtEpochMillis = taipeiTime("2026-05-31T23:50:00").toEpochMilliseconds(),
            recentOrders = listOf(makeRecentItem(lastDayOrder)),
        )
        clock.instant = taipeiTime("2026-05-31T23:50:00")
        send(Started)
        receiveLedger(listOf(lastDayOrder))
        receiveOverview(overview)

        // When
        clock.instant = taipeiTime("2026-06-01T00:30:00")
        environment.send(AppEnvironmentEvent.FOREGROUND)

        // Then
        receive(EnvironmentChanged)
        receiveOverview(
            overview.copy(
                calculatedAtEpochMillis = taipeiTime("2026-06-01T00:30:00").toEpochMilliseconds(),
                month = makeMonth(revenue = "0", orderCount = 0, change = "-1", marginChange = "-1"),
                profitTrend = makeTrend(1 to 1000.0),
            ),
        )
    }

    /** 驗證改時區並收到重大時間變更後，以新時區劃分月份並交出新的時區識別碼 */
    @Test
    fun events_改時區後收到重大時間變更_以新時區計算() = testDashboard {
        // Given
        val firstDayOrder = makeLedgerOrder(id = "1", chargedAmount = "1000", date = taipeiTime("2026-05-01T08:00:00"))
        val overview = mayOverview.copy(recentOrders = listOf(makeRecentItem(firstDayOrder)))
        val losAngeles = LedgerCalendarSettings(timeZoneId = "America/Los_Angeles", firstWeekday = 1)
        send(Started)
        receiveLedger(listOf(firstDayOrder))
        receiveOverview(overview)

        // When
        calendarSource.settings = losAngeles
        environment.send(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)

        // Then
        receive(EnvironmentChanged)
        receiveOverview(
            overview.copy(
                timeZoneId = "America/Los_Angeles",
                month = makeMonth(revenue = "0", orderCount = 0, change = "-1", marginChange = "-1"),
                profitTrend = makeTrend(1 to 1000.0),
            ),
            calendarSettings = losAngeles,
        )
    }

    /** 驗證還沒讀到訂單時收到環境事件不計算 */
    @Test
    fun events_還沒讀到訂單_不計算() = testDashboard {
        // Given
        send(Started)
        testScope.testScheduler.runCurrent()

        // When
        environment.send(AppEnvironmentEvent.FOREGROUND)

        // Then
        receive(EnvironmentChanged)
    }

    /** 驗證平台回報無效的曆法時記錄一次，沿用上一次有效的時區，不改用 UTC */
    @Test
    fun events_曆法設定無效_沿用上一次的時區() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)

        // When
        calendarSource.settings = LedgerCalendarSettings(timeZoneId = "Asia/Nowhere", firstWeekday = 1)
        environment.send(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)

        // Then
        receive(EnvironmentChanged)
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：CALCULATE，InvalidCalendar")
        receiveOverview(mayOverview)
    }

    /** 驗證第一次計算時曆法就無效時顯示讀取失敗，重試時不重新讀取，以現有內容重新計算 */
    @Test
    fun results_第一次計算時曆法無效_顯示讀取失敗而且重試時以現有內容重算() = testDashboard {
        // Given
        calendarSource.settings = LedgerCalendarSettings(timeZoneId = "Asia/Taipei", firstWeekday = 0)
        send(Started)
        receiveLedger(listOf(mayOrder))
        receive(DashboardCalculationFailed) { copy(content = DashboardContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：CALCULATE，InvalidCalendar")
        calendarSource.settings = taipeiCalendar

        // When
        send(DashboardIntent.RetryRequested) { copy(content = DashboardContent.Loading) }

        // Then
        receiveOverview(mayOverview)
        assertEquals(0, orderSource.reloadCount)
        assertEquals(0, campaignSource.reloadCount)
    }

    // spectra-scenario: shared-presentation-store / Changing the monthly goal on the settings screen
    /** 驗證其他程式碼改了保存的月目標時，進度立刻重新計算 */
    @Test
    fun preferences_外部修改月目標_進度重新計算() = testDashboard(monthlyGoal = 2000.0) {
        // Given
        val overview = mayOverview.copy(goal = DashboardGoal(amount = "2000", progress = 0.5, percent = 50))
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(overview)

        // When
        storage.setDouble(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY, 4000.0)
        storage.notifyExternalChange()

        // Then
        receive(MonthlyGoalChanged("4000")) { copy(monthlyGoalTwd = "4000") }
        receiveOverview(overview.copy(goal = DashboardGoal(amount = "4000", progress = 0.25, percent = 25)))
    }

    // spectra-scenario: app-settings / A deliberately cleared goal stays cleared
    /** 驗證月目標改成 0 後沒有目標進度 */
    @Test
    fun preferences_月目標改成0_沒有目標進度() = testDashboard(monthlyGoal = 2000.0) {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview.copy(goal = DashboardGoal(amount = "2000", progress = 0.5, percent = 50)))

        // When
        storage.setDouble(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY, 0.0)
        storage.notifyExternalChange()

        // Then
        receive(MonthlyGoalChanged("0")) { copy(monthlyGoalTwd = "0") }
        receiveOverview(mayOverview)
    }

    /** 驗證只改其他設定時不重新計算 */
    @Test
    fun preferences_只改其他設定_不重新計算() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)

        // When
        storage.setBoolean(PreferencesCodec.AI_SUMMARY_ENABLED_KEY, true)
        storage.notifyExternalChange()

        // Then
        // 重新計算時會有沒說明的意圖，結束時的檢查會失敗
        testScope.testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / An order changes while another tab is on screen
    // spectra-scenario: shared-presentation-store / The tab returns after a change
    // spectra-scenario: shared-presentation-store / The order count badge follows a change
    /** 驗證分頁不在畫面上時，新增訂單只更新進行中的筆數；回到畫面才以最新的訂單計算一次 */
    @Test
    fun results_分頁不在畫面上時新增兩次訂單_回到畫面才計算一次() = testDashboard {
        // Given
        val orders = (10..11).map { day ->
            makeLedgerOrder(id = "$day", chargedAmount = "500", date = taipeiTime("2026-05-${day}T12:00:00"))
        }
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)
        send(DashboardIntent.TabVisibilityChanged(isVisible = false)) { hidden(isDeferred = false) }

        // When
        receiveDeferredLedger(listOf(mayOrder, orders[0]))
        receiveDeferredLedger(listOf(mayOrder) + orders)
        testScope.testScheduler.runCurrent()

        // Then
        send(DashboardIntent.TabVisibilityChanged(isVisible = true)) { catchingUp() }
        receiveOverview(
            mayOverview.copy(
                month = makeMonth(revenue = "2000", orderCount = 3),
                activeOrderCount = 3,
                profitTrend = makeTrend(0 to 2000.0),
                recentOrders = listOf(makeRecentItem(orders[1]), makeRecentItem(orders[0]), makeRecentItem(mayOrder)),
            ),
        )
    }

    // spectra-scenario: shared-presentation-store / The tab returns without a change
    /** 驗證離開畫面的期間沒有任何變更時，回到畫面不重新計算 */
    @Test
    fun send_離開期間沒有變更_回到畫面不重新計算() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)
        send(DashboardIntent.TabVisibilityChanged(isVisible = false)) { hidden(isDeferred = false) }

        // When
        send(DashboardIntent.TabVisibilityChanged(isVisible = true)) { shown() }

        // Then
        // 重新計算時會有沒說明的意圖，結束時的檢查會失敗
        testScope.testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The first content is computed off screen
    /** 驗證分頁不在畫面上而且還沒有統計時照常計算，第一次切換過去就有內容 */
    @Test
    fun results_分頁不在畫面上而且還沒有統計_照常計算() = testDashboard {
        // Given
        send(Started)
        send(DashboardIntent.TabVisibilityChanged(isVisible = false)) { hidden(isDeferred = false) }

        // When
        receiveLedger(listOf(mayOrder))

        // Then
        receiveOverview(mayOverview)
    }

    /** 驗證分頁不在畫面上時訂單全部刪除，立刻換成首次使用的內容，再新增訂單時照常計算 */
    @Test
    fun results_分頁不在畫面上時訂單清空後新增_立刻換成新的內容() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)
        send(DashboardIntent.TabVisibilityChanged(isVisible = false)) { hidden(isDeferred = false) }

        // When
        receiveNoOrders()
        receiveLedger(listOf(mayOrder))

        // Then
        receiveOverview(mayOverview)
    }

    /** 驗證離開期間改了月目標又回到前景，畫面出現時以當時的時間與新的月目標計算一次 */
    @Test
    fun send_離開期間改了月目標與時間_畫面出現時計算一次() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)
        send(DashboardIntent.TabVisibilityChanged(isVisible = false)) { hidden(isDeferred = false) }
        storage.setDouble(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY, 4000.0)
        storage.notifyExternalChange()
        receive(MonthlyGoalChanged("4000")) { copy(monthlyGoalTwd = "4000").hidden(isDeferred = true) }
        clock.instant = taipeiTime("2026-05-12T18:00:00")
        environment.send(AppEnvironmentEvent.FOREGROUND)
        receive(EnvironmentChanged)

        // When
        send(DashboardIntent.ScreenAppeared) { catchingUp() }

        // Then
        receiveOverview(
            mayOverview.copy(
                calculatedAtEpochMillis = taipeiTime("2026-05-12T18:00:00").toEpochMilliseconds(),
                goal = DashboardGoal(amount = "4000", progress = 0.25, percent = 25),
            ),
        )
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證補算還沒完成時畫面出現不重新啟動計算，完成之後畫面出現照常重新計算 */
    @Test
    fun send_補算中畫面出現_完成前不重新啟動計算() = runTest {
        // 不用 `StoreTester`：要讓計算停在完成之前
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = false))
        publishRevenue(400)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(DashboardIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)

        // When
        finishHeldComputations(computeDispatcher)
        store.send(DashboardIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals("400", revenueOf(store))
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
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = false))
        publishRevenue(400)
        publishOrderFailure(orderSource, campaignSource)
        testScheduler.runCurrent()
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(DashboardIntent.ScreenAppeared)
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
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = false))
        publishRevenue(400)

        // When
        store.send(DashboardIntent.ScreenAppeared)
        testScheduler.runCurrent()
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        finishHeldComputations(computeDispatcher)
        assertEquals("400", revenueOf(store))
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算還沒完成時使用者要求重試，重新啟動計算 */
    @Test
    fun send_補算中要求重試_重新啟動計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = false))
        publishRevenue(400)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(DashboardIntent.RetryRequested)
        testScheduler.runCurrent()

        // Then
        assertEquals(2, computeDispatcher.heldCount)
        finishHeldComputations(computeDispatcher)
        assertEquals("400", revenueOf(store))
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
        publishRevenue(400)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = false))

        // When
        finishHeldComputations(computeDispatcher)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // Then
        assertEquals("400", revenueOf(store))
        assertEquals(0, computeDispatcher.heldCount)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證計算進行中離開畫面後收到新訂單時取消過時的計算，回到畫面以最新的訂單補算 */
    @Test
    fun results_計算中離開畫面後收到新內容_取消計算並於回到畫面時補算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        publishRevenue(400)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = false))

        // When
        publishRevenue(500)
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals("1000", revenueOf(store))

        // When
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals("500", revenueOf(store))
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算失敗後保留原本的統計，下次畫面出現照常重新計算 */
    @Test
    fun results_補算失敗_下次畫面出現照常計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val reporter = RecordingFaultReporter()
        val store = openHeldStore(computeDispatcher, reporter)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = false))
        val unreadableOrder = mayOrder.copy(chargedAmount = BigDecimal.parseString("1" + "0".repeat(38)))
        publishLedger(orderSource, campaignSource, listOf(unreadableOrder))
        testScheduler.runCurrent()
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // When
        store.send(DashboardIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        assertEquals("1000", revenueOf(store))
        assertEquals(listOf(StoreFaultKind.EFFECT_FAILED), reporter.faults.map { it.kind })
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算還沒完成時訂單全部刪除，直接換成首次使用的內容並結束補算 */
    @Test
    fun results_補算中訂單清空_換成首次使用的內容並結束補算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = false))
        publishRevenue(400)
        store.send(DashboardIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        publishLedger(orderSource, campaignSource, emptyList())
        testScheduler.runCurrent()

        // Then
        assertEquals(DashboardContent.Onboarding, store.state.value.content)
        assertEquals(ResidentTabActivity(), store.state.value.inputs.tab)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: campaign-analytics-surfaces / Navigate from the dashboard card
    /** 驗證點選進行中的開團，送出一次前往該開團詳情的輸出，狀態不變 */
    @Test
    fun send_點選開團_輸出前往該開團的詳情() = testDashboard {
        // Given
        send(Started)
        receiveLedger(listOf(mayOrder.copy(campaignNames = listOf("A團"))), listOf(makeCampaign("A團")))
        receiveOverview(mayOverview.copy(ongoingCampaigns = listOf(makePendingCampaignItem("A團"))))

        // When
        send(DashboardIntent.CampaignTapped("A團"))

        // Then
        expectOutputs(DashboardOutput.Navigate(Destination.CampaignDetail("A團-id")))
    }

    // spectra-scenario: campaign-analytics-surfaces / The selected campaign no longer exists
    /** 驗證點選的開團已經不在帳本裡時，送出一次前往開團清單的輸出 */
    @Test
    fun send_點選已不存在的開團_輸出前往開團清單() = testDashboard {
        // Given
        send(Started)

        // When
        send(DashboardIntent.CampaignTapped("A團"))

        // Then
        expectOutputs(DashboardOutput.Navigate(Destination.AllCampaigns))
    }

    /** 驗證點選建立第一筆訂單，送出一次前往新增訂單的輸出 */
    @Test
    fun send_點選建立第一筆訂單_輸出前往新增訂單() = testDashboard {
        // Given
        send(Started)

        // When
        send(DashboardIntent.NewOrderTapped)

        // Then
        expectOutputs(DashboardOutput.Navigate(Destination.OrderForm(OrderEditSeed.New(campaignName = null))))
    }

    /** 驗證點選查看全部，送出一次前往訂單清單的輸出 */
    @Test
    fun send_點選查看全部訂單_輸出前往訂單清單() = testDashboard {
        // Given
        send(Started)

        // When
        send(DashboardIntent.AllOrdersTapped)

        // Then
        expectOutputs(DashboardOutput.Navigate(Destination.AllOrders))
    }

    /** 驗證計算丟出例外時回報錯誤並顯示讀取失敗，不把金額當成 0；訂閱仍在，訂單修正後照常顯示 */
    @Test
    fun results_金額超過可以讀回的位數_顯示讀取失敗而且修正後照常顯示() = testDashboard {
        // Given
        val unreadableOrder = mayOrder.copy(chargedAmount = BigDecimal.parseString("1" + "0".repeat(38)))
        send(Started)

        // When
        receiveLedger(listOf(unreadableOrder))

        // Then
        expectFault(StoreFaultKind.EFFECT_FAILED)
        receive(DashboardCalculationFailed) { copy(content = DashboardContent.Failed) }
        receiveLedger(listOf(mayOrder))
        receiveOverview(mayOverview)
    }

    /** 驗證前一次計算還沒完成就收到新的訂單時，即使舊的計算較晚完成，畫面仍是新訂單的結果 */
    @Test
    fun results_舊的計算較晚完成_畫面是新訂單的結果() = runTest {
        // 不用 `StoreTester`：它的兩個派送器用同一個排程器，無法讓舊的計算排在新的之後完成
        // Given
        storage.setDouble(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY, 0.0)
        val computeDispatcher = HeldDispatcher()
        val store = openStore(
            StoreRuntime(
                mainDispatcher = StandardTestDispatcher(testScheduler),
                computeDispatcher = computeDispatcher,
                isMainThread = { true },
                faultReporter = RecordingFaultReporter(),
            ),
        )
        publishLedger(orderSource, campaignSource, listOf(mayOrder.copy(chargedAmount = BigDecimal.fromInt(1))))
        testScheduler.runCurrent()
        publishLedger(orderSource, campaignSource, listOf(mayOrder))
        testScheduler.runCurrent()
        val heldComputations = computeDispatcher.heldCount

        // When
        computeDispatcher.runNewestFirst()
        testScheduler.runCurrent()

        // Then
        assertEquals(2, heldComputations)
        assertEquals(mayOverview, store.state.value.content)
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: app-settings / The overview goal uses the stored goal from the first frame
    // spectra-scenario: app-settings / The overview goal uses the stored goal from the first frame / stored goal of 50,000
    /** 驗證已有保存的月目標時，第一次顯示的統計就採用它，中間沒有預設目標的結果 */
    @Test
    fun makeDashboardStore_已有保存的月目標_第一次顯示就採用() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式
        // Given
        storage.setDouble(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY, 50_000.0)
        publishLedger(orderSource, campaignSource, listOf(mayOrder.copy(chargedAmount = BigDecimal.fromInt(25_000))))

        // When
        val store = openStore(makeTestRuntime())
        val initialGoal = store.state.value.monthlyGoalTwd
        testScheduler.runCurrent()
        val content = store.state.value.content
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals("50000", initialGoal)
        assertEquals(
            DashboardGoal(amount = "50000", progress = 0.5, percent = 50),
            (content as DashboardContent.Overview).goal,
        )
    }

    /** 驗證建立 Store 後不必送意圖就開始讀取，關閉後停止訂閱 */
    @Test
    fun makeDashboardStore_建立後_立刻開始讀取() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式
        // Given
        val reporter = RecordingFaultReporter()

        // When
        val store = openStore(makeTestRuntime(reporter))
        publishLedger(orderSource, campaignSource, emptyList())
        testScheduler.runCurrent()
        val subscribersWhileOpen = listOf(orderSource.subscriberCount, campaignSource.subscriberCount)
        val content = store.state.value.content
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(1, 1), subscribersWhileOpen)
        assertEquals(DashboardContent.Onboarding, content)
        assertEquals(listOf(0, 0), listOf(orderSource.subscriberCount, campaignSource.subscriberCount))
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /**
     * 以窮舉的方式測試總覽頁的 reducer
     *
     * @param monthlyGoal 建立前已經保存的月目標；預設是 0，統計沒有目標進度
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testDashboard(
        monthlyGoal: Double = 0.0,
        body: suspend StoreTester<DashboardState, DashboardIntent, DashboardOutput>.() -> Unit,
    ): TestResult {
        storage.setDouble(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY, monthlyGoal)
        return testStore(
            makeReducer = {
                DashboardReducer(
                    orders = orderSource,
                    campaigns = campaignSource,
                    preferences = PreferencesRepository(storage, backgroundScope),
                    environmentEvents = AppEnvironmentEventBus(environment, backgroundScope),
                    clock = clock,
                    calendarSource = calendarSource,
                    nameCollator = collator,
                )
            },
            runningEffects = setOf<EffectKey>(
                DashboardEffectKey.OBSERVE_LEDGER,
                DashboardEffectKey.OBSERVE_MONTHLY_GOAL,
                DashboardEffectKey.OBSERVE_ENVIRONMENT,
            ),
            body = body,
        )
    }

    /**
     * 以建立 Store 的函式建立總覽頁的 Store
     *
     * @param runtime 執行環境
     * @return 已經開始讀取的 Store
     */
    private fun TestScope.openStore(runtime: StoreRuntime): Store<DashboardState, DashboardIntent, DashboardOutput> =
        makeDashboardStore(
            runtime = runtime,
            orders = orderSource,
            campaigns = campaignSource,
            preferences = PreferencesRepository(storage, backgroundScope),
            environmentEvents = AppEnvironmentEventBus(environment, backgroundScope),
            clock = clock,
            calendarSource = calendarSource,
            nameCollator = collator,
        )

    /**
     * 建立已經顯示 [mayOrder] 統計的 Store，之後的計算停在完成之前
     *
     * @param computeDispatcher 暫停計算的派送器
     * @param reporter 記錄錯誤的物件
     * @return 所在分頁在畫面上的 Store
     */
    private fun TestScope.openHeldStore(
        computeDispatcher: HeldDispatcher,
        reporter: RecordingFaultReporter = RecordingFaultReporter(),
    ): Store<DashboardState, DashboardIntent, DashboardOutput> {
        val store = openStore(makeTestRuntime(reporter, computeDispatcher = computeDispatcher))
        publishLedger(orderSource, campaignSource, listOf(mayOrder))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)
        return store
    }

    /**
     * 帳本改成只有一筆指定收款的 [mayOrder]，並處理到計算啟動
     *
     * @param amount 收款金額
     */
    private fun TestScope.publishRevenue(amount: Int) {
        val order = mayOrder.copy(chargedAmount = BigDecimal.fromInt(amount))
        publishLedger(orderSource, campaignSource, listOf(order))
        testScheduler.runCurrent()
    }

    /**
     * 目前顯示的本月營業額
     *
     * @param store 已經顯示統計的 Store
     * @return 營業額
     */
    private fun revenueOf(store: Store<DashboardState, DashboardIntent, DashboardOutput>): String =
        (store.state.value.content as DashboardContent.Overview).month.revenue

    /**
     * 兩個查詢以同一個序號讀到內容，並說明收到的意圖；計算的結果另外以 [receiveOverview] 說明
     *
     * @param orders 查詢讀到的訂單，至少一筆
     * @param campaigns 查詢讀到的開團
     */
    private fun StoreTester<DashboardState, DashboardIntent, DashboardOutput>.receiveLedger(
        orders: List<LedgerOrder>,
        campaigns: List<Campaign> = emptyList(),
    ) {
        publishLedger(orderSource, campaignSource, orders, campaigns)
        expectLedger(orders, campaigns)
    }

    /**
     * 說明下一個收到的訂單與開團
     *
     * @param orders 查詢送出的同一個訂單清單
     * @param campaigns 查詢送出的同一個開團清單
     * @param isCampaignReadFailed 開團這次是否讀取失敗
     */
    private fun StoreTester<DashboardState, DashboardIntent, DashboardOutput>.expectLedger(
        orders: List<LedgerOrder>,
        campaigns: List<Campaign> = emptyList(),
        isCampaignReadFailed: Boolean = false,
    ) {
        val ledger = StatisticsLedger(orders, campaigns)
        receive(LedgerReceived(ledger, isCampaignReadFailed)) {
            copy(
                activeOrderCount = orders.activeOrderCount(),
                inputs = inputs.copy(ledger = ledger, isReloadNeeded = isCampaignReadFailed),
            )
        }
    }

    /**
     * 分頁不在畫面上時兩個查詢讀到內容，並說明只更新進行中的筆數、記下略過計算
     *
     * @param orders 查詢讀到的訂單，至少一筆
     */
    private fun StoreTester<DashboardState, DashboardIntent, DashboardOutput>.receiveDeferredLedger(
        orders: List<LedgerOrder>,
    ) {
        publishLedger(orderSource, campaignSource, orders)
        val ledger = StatisticsLedger(orders, emptyList())
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) {
            copy(activeOrderCount = orders.size, inputs = inputs.copy(ledger = ledger)).hidden(isDeferred = true)
        }
    }

    /**
     * 所在的分頁離開畫面的狀態
     *
     * @param isDeferred 是否已經略過計算
     * @return 內容不變的狀態
     */
    private fun DashboardState.hidden(isDeferred: Boolean): DashboardState =
        copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false, isCalculationDeferred = isDeferred)))

    /**
     * 所在的分頁在畫面上的狀態
     *
     * @return 內容不變的狀態
     */
    private fun DashboardState.shown(): DashboardState = copy(inputs = inputs.copy(tab = ResidentTabActivity()))

    /**
     * 回到畫面、略過的計算還沒補完的狀態
     *
     * @return 內容不變的狀態
     */
    private fun DashboardState.catchingUp(): DashboardState =
        copy(inputs = inputs.copy(tab = ResidentTabActivity(isCatchingUp = true)))

    /** 兩個查詢讀到空的內容，並說明換成首次使用的內容 */
    private fun StoreTester<DashboardState, DashboardIntent, DashboardOutput>.receiveNoOrders() {
        val orders = emptyList<LedgerOrder>()
        publishLedger(orderSource, campaignSource, orders)
        val ledger = StatisticsLedger(orders, emptyList())
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) {
            copy(content = DashboardContent.Onboarding, activeOrderCount = 0, inputs = inputs.copy(ledger = ledger))
        }
    }

    /**
     * 說明計算完成後顯示的統計
     *
     * @param expected 預期的統計
     * @param calendarSettings 預期採用的曆法設定
     */
    private fun StoreTester<DashboardState, DashboardIntent, DashboardOutput>.receiveOverview(
        expected: DashboardContent.Overview,
        calendarSettings: LedgerCalendarSettings = taipeiCalendar,
    ) {
        receive(OverviewCalculated(expected, calendarSettings)) {
            val tab = inputs.tab.finishingCatchUp()
            copy(content = expected, inputs = inputs.copy(calendarSettings = calendarSettings, tab = tab))
        }
    }

    /** 還沒有內容時讓訂單讀取失敗，並說明顯示讀取失敗 */
    private fun StoreTester<DashboardState, DashboardIntent, DashboardOutput>.failFirstLoad() {
        publishOrderFailure(orderSource, campaignSource)
        receive(DashboardLoadFailed) {
            copy(content = DashboardContent.Failed, inputs = inputs.copy(isReloadNeeded = true))
        }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 已經有內容時讓訂單重新讀取失敗，並說明內容不變 */
    private fun StoreTester<DashboardState, DashboardIntent, DashboardOutput>.failReload() {
        publishOrderFailure(orderSource, campaignSource)
        receive(DashboardLoadFailed) { copy(inputs = inputs.copy(isReloadNeeded = true)) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /**
     * 說明下一個訂閱帳本時記下的讀取失敗
     *
     * @param code 查詢名稱與失敗的種類
     */
    private fun StoreTester<DashboardState, DashboardIntent, DashboardOutput>.expectReadFault(code: String) {
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：OBSERVE_LEDGER，$code")
    }

    /**
     * 讀取失敗後重新讀取時的狀態
     *
     * @return 回到載入中，並清掉要重新讀取的標記
     */
    private fun DashboardState.reloading(): DashboardState =
        copy(content = DashboardContent.Loading, inputs = inputs.copy(isReloadNeeded = false))

    /**
     * 預期的本月金額；沒有成本，所以淨獲利等於營業額
     *
     * @param revenue 營業額
     * @param orderCount 計入營收的筆數
     * @param change 營業額與淨獲利相對上月的成長率
     * @param marginChange 毛利率和上月的差
     * @return 預期的 [DashboardMonth]
     */
    private fun makeMonth(
        revenue: String,
        orderCount: Int,
        change: String? = null,
        marginChange: String? = null,
    ) = DashboardMonth(
        revenue = revenue,
        cost = "0",
        profit = revenue,
        margin = if (revenue == "0") "0" else "1",
        orderCount = orderCount,
        revenueChange = change,
        costChange = null,
        profitChange = change,
        marginChange = marginChange,
    )

    /**
     * 預期的近 12 個月走勢
     *
     * @param profits 幾個月前與那個月的淨獲利；沒有列出的月份是 0
     * @return 由舊到新的 12 個值
     */
    private fun makeTrend(vararg profits: Pair<Int, Double>): List<Double> {
        val profitByMonthsAgo = profits.toMap()
        return List(12) { profitByMonthsAgo[11 - it] ?: 0.0 }
    }

    /**
     * 預期的最近訂單；訂單沒有商品與成本
     *
     * @param order 對應的訂單
     * @return 預期的 [RecentOrderItem]
     */
    private fun makeRecentItem(order: LedgerOrder) = RecentOrderItem(
        id = order.id,
        customerName = "Amy",
        status = order.status,
        orderedAtEpochMillis = order.date.toEpochMilliseconds(),
        itemSummary = null,
        categories = emptyList(),
        revenue = order.chargedAmount.toStringExpanded(),
        profit = order.chargedAmount.toStringExpanded(),
    )

    /**
     * 預期的進行中開團，只有一筆 1000 元、還沒收款與到貨的訂單
     *
     * @param name 開團名稱
     * @return 1 筆訂單的 [OngoingCampaignItem]
     */
    private fun makePendingCampaignItem(name: String) =
        makeEmptyCampaignItem(name).copy(orderCount = 1, receivables = "1000", activeCount = 1)

    /**
     * 預期的進行中開團，沒有任何訂單
     *
     * @param name 開團名稱
     * @return 筆數、金額與比例都是 0 的 [OngoingCampaignItem]
     */
    private fun makeEmptyCampaignItem(name: String) = OngoingCampaignItem(
        id = "$name-id",
        name = name,
        orderCount = 0,
        receivables = "0",
        receivedAmount = "0",
        receivedRatio = 0.0,
        arrivedCount = 0,
        activeCount = 0,
        deliveryRatio = 0.0,
    )
}
