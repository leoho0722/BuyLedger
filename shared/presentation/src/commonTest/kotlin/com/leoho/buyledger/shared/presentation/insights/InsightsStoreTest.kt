@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.insights

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvent
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.data.PersistenceFailure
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

/** 測試分析頁的 Store：讀取、計算、趨勢期間、日期與曆法、失敗、重試與輸出 */
class InsightsStoreTest {

    /** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 由測試送出結果的訂單查詢；每個測試各有一個 */
    private val orderSource = FakeLedgerQuerySource<List<LedgerOrder>>()

    /** 由測試送出結果的開團查詢 */
    private val campaignSource = FakeLedgerQuerySource<List<Campaign>>()

    /** 由測試送出的環境事件 */
    private val environment = ControlledEnvironmentEvents()

    /** 現在時間，一開始是台北的 2026-05-12 (週二) 10:00 */
    private val clock = AdjustableClock(taipeiTime("2026-05-12T10:00:00"))

    /** 裝置的曆法設定，一開始是台北 */
    private val calendarSource = AdjustableCalendarSource()

    /** 今天的訂單，收款 1000 元 */
    private val todayOrder = makeLedgerOrder(id = "1", chargedAmount = "1000", date = taipeiTime("2026-05-12T08:00:00"))

    /** 2026-05-12 往前 12 個月的走勢標籤，由舊到新 */
    private val monthLabels = listOf(
        "25/06", "25/07", "25/08", "25/09", "25/10", "25/11", "25/12", "26/01", "26/02", "26/03", "26/04", "26/05",
    )

    /** 2026-05-12 往前 30 天的走勢標籤，由舊到新 */
    private val dayLabels = (13..30).map { "04/$it" } + (1..12).map { "05/${it.toString().padStart(2, '0')}" }

    /** 只有 [todayOrder] 時，過去 12 個月的統計 */
    private val todayAnalytics = InsightsContent.Analytics(
        range = InsightsRange.TWELVE_MONTHS,
        trend = makeTrend(monthLabels, "26/05" to "1000"),
        totalProfit = "1000",
        profitChange = null,
        categories = emptyList(),
        costSegments = emptyList(),
        totalCost = "0",
        campaignRanks = emptyList(),
        heatmap = InsightsOrderHeatmap(
            cells = listOf(InsightsHeatmapCell(week = 7, weekday = 1, orderCount = 1)),
            maxCount = 1,
        ),
    )

    // spectra-scenario: analytics-trend-comparison / No figures are shown before the first computation has finished
    // spectra-scenario: analytics-trend-comparison / No figures are shown before the first computation has finished / what each screen shows
    /** 驗證開始讀取後、查詢還沒有結果時是載入中，而且兩個查詢都已經訂閱 */
    @Test
    fun send_開始讀取後還沒有結果_維持載入中() = testInsights {
        // Given / When
        send(Started)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, orderSource.subscriberCount)
        assertEquals(1, campaignSource.subscriberCount)
    }

    /** 驗證讀到的訂單是空的時顯示空狀態 */
    @Test
    fun results_沒有訂單_顯示空狀態() = testInsights {
        // Given
        send(Started)

        // When / Then
        receiveNoOrders()
    }

    // spectra-scenario: analytics-trend-comparison / No prior comparison
    /** 驗證過去 12 個月的走勢、期間獲利、類別排行與熱力圖；上一個期間沒有訂單時沒有成長率 */
    @Test
    fun results_三筆訂單_顯示過去12個月的統計() = testInsights {
        // Given
        val orders = listOf(
            makeLedgerOrder("1", "1000", taipeiTime("2026-05-03T12:00:00"), categories = listOf("票券")),
            makeLedgerOrder("2", "500", taipeiTime("2026-05-10T12:00:00"), categories = listOf(" 票券 ", "")),
            makeLedgerOrder("3", "750", taipeiTime("2026-04-20T12:00:00"), categories = listOf("服飾")),
        )
        send(Started)

        // When
        receiveLedger(orders)

        // Then
        receiveAnalytics(
            todayAnalytics.copy(
                trend = makeTrend(monthLabels, "26/04" to "750", "26/05" to "1500"),
                totalProfit = "2250",
                categories = listOf(
                    InsightsCategoryItem(name = "票券", profit = "1500", ratio = 1.0),
                    InsightsCategoryItem(name = "服飾", profit = "750", ratio = 0.5),
                ),
                heatmap = InsightsOrderHeatmap(
                    cells = listOf(
                        InsightsHeatmapCell(week = 4, weekday = 0, orderCount = 1),
                        InsightsHeatmapCell(week = 5, weekday = 6, orderCount = 1),
                        InsightsHeatmapCell(week = 6, weekday = 6, orderCount = 1),
                    ),
                    maxCount = 1,
                ),
            ),
        )
    }

    /** 驗證成本結構依序列出五種成本，費用帶有名稱 */
    @Test
    fun results_五種成本_依種類列出成本結構() = testInsights {
        // Given
        val order = todayOrder.copy(
            itemCost = BigDecimal.fromInt(100),
            domesticShipping = BigDecimal.fromInt(20),
            internationalShipping = BigDecimal.fromInt(30),
            foreignDomesticShipping = BigDecimal.fromInt(40),
            feeEntries = listOf(
                OrderFeeEntry(
                    name = "包材",
                    calculation = FeeCalculation.FIXED_AMOUNT,
                    rateBase = FeeRateBase.CHARGED_AMOUNT,
                    rounding = FeeRounding.UNROUNDED,
                    value = BigDecimal.fromInt(10),
                    origin = FeeEntryOrigin.OTHER,
                ),
            ),
        )
        send(Started)

        // When
        receiveLedger(listOf(order))

        // Then
        receiveAnalytics(
            todayAnalytics.copy(
                trend = makeTrend(monthLabels, "26/05" to "800"),
                totalProfit = "800",
                costSegments = listOf(
                    InsightsCostItem(InsightsCostKind.ItemCost, "100"),
                    InsightsCostItem(InsightsCostKind.DomesticShipping, "20"),
                    InsightsCostItem(InsightsCostKind.InternationalShipping, "30"),
                    InsightsCostItem(InsightsCostKind.ForeignDomesticShipping, "40"),
                    InsightsCostItem(InsightsCostKind.Fee("包材"), "10"),
                ),
                totalCost = "200",
            ),
        )
    }

    // spectra-scenario: analytics-trend-comparison / Figures follow data changes
    /** 驗證顯示統計時收到變更後的訂單，直接換成新的統計，中間不回到載入中 */
    @Test
    fun results_顯示中訂單改變_直接換成新的統計() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)

        // When
        receiveLedger(listOf(todayOrder.copy(chargedAmount = BigDecimal.fromInt(1500))))

        // Then
        receiveAnalytics(
            todayAnalytics.copy(trend = makeTrend(monthLabels, "26/05" to "1500"), totalProfit = "1500"),
        )
    }

    // spectra-scenario: campaign-analytics-surfaces / Insights shows the per-campaign ranking on a cold launch
    // spectra-scenario: campaign-analytics-surfaces / Profit ranking is shown
    /** 驗證開團改變後毛利排行由高到低重新排列，沒有訂單的開團不列出 */
    @Test
    fun results_開團改變_毛利排行依最新的開團排列() = testInsights {
        // Given
        val orders = listOf(
            todayOrder.copy(chargedAmount = BigDecimal.fromInt(500), campaignNames = listOf("A團")),
            todayOrder.copy(id = "2", chargedAmount = BigDecimal.fromInt(2000), campaignNames = listOf("B團")),
        )
        val analytics = todayAnalytics.copy(
            trend = makeTrend(monthLabels, "26/05" to "2500"),
            totalProfit = "2500",
            heatmap = InsightsOrderHeatmap(
                cells = listOf(InsightsHeatmapCell(week = 7, weekday = 1, orderCount = 2)),
                maxCount = 2,
            ),
        )
        send(Started)
        receiveLedger(orders)
        receiveAnalytics(analytics)

        // When
        receiveLedger(orders, listOf(makeCampaign("A團"), makeCampaign("B團"), makeCampaign("C團")))

        // Then
        receiveAnalytics(
            analytics.copy(
                campaignRanks = listOf(
                    InsightsCampaignRankItem(id = "B團-id", rank = 1, campaignName = "B團", profit = "2000", ratio = 1.0),
                    InsightsCampaignRankItem(id = "A團-id", rank = 2, campaignName = "A團", profit = "500", ratio = 0.25),
                ),
            ),
        )
    }

    // spectra-scenario: ui-test-launch-harness / Date-dependent grouping is stable
    /** 驗證選擇的期間立刻改變，算完之前保留原本期間的統計，算完後走勢、期間獲利與成長率換成新期間 */
    @Test
    fun send_選擇過去30天_走勢與期間獲利依新期間計算() = testInsights {
        // Given
        val olderOrder = makeLedgerOrder(id = "2", chargedAmount = "500", date = taipeiTime("2026-04-02T12:00:00"))
        val analytics = todayAnalytics.copy(
            trend = makeTrend(monthLabels, "26/04" to "500", "26/05" to "1000"),
            totalProfit = "1500",
            heatmap = InsightsOrderHeatmap(
                cells = listOf(
                    InsightsHeatmapCell(week = 1, weekday = 3, orderCount = 1),
                    InsightsHeatmapCell(week = 7, weekday = 1, orderCount = 1),
                ),
                maxCount = 1,
            ),
        )
        send(Started)
        receiveLedger(listOf(todayOrder, olderOrder))
        receiveAnalytics(analytics)

        // When
        send(InsightsIntent.RangeSelected(InsightsRange.THIRTY_DAYS)) {
            copy(selectedRange = InsightsRange.THIRTY_DAYS)
        }

        // Then
        receiveAnalytics(
            analytics.copy(
                range = InsightsRange.THIRTY_DAYS,
                trend = makeTrend(dayLabels, "05/12" to "1000"),
                totalProfit = "1000",
                profitChange = "1",
            ),
        )
    }

    /** 驗證選擇和目前相同的期間時不重新計算 */
    @Test
    fun send_選擇相同的期間_不重新計算() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)

        // When
        send(InsightsIntent.RangeSelected(InsightsRange.TWELVE_MONTHS))

        // Then
        // 重新計算時會有沒說明的意圖，結束時的檢查會失敗
        testScope.testScheduler.runCurrent()
    }

    /** 驗證還沒讀到訂單時選擇的期間會保留，讀到後以它計算 */
    @Test
    fun send_讀到訂單前選擇過去6個月_讀到後以它計算() = testInsights {
        // Given
        send(Started)

        // When
        send(InsightsIntent.RangeSelected(InsightsRange.SIX_MONTHS)) {
            copy(selectedRange = InsightsRange.SIX_MONTHS)
        }

        // Then
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(
            todayAnalytics.copy(
                range = InsightsRange.SIX_MONTHS,
                trend = makeTrend(
                    listOf("2025/12", "2026/01", "2026/02", "2026/03", "2026/04", "2026/05"),
                    "2026/05" to "1000",
                ),
            ),
        )
    }

    /** 驗證開團改名時只有訂單讀完不計算，開團追上後只計算一次，而且用的是兩份新內容 */
    @Test
    fun results_訂單先讀到新的序號_開團追上後以新的兩份內容計算一次() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder.copy(campaignNames = listOf("A團"))), listOf(makeCampaign("A團")))
        receiveAnalytics(todayAnalytics.copy(campaignRanks = listOf(makeSoleRank("A團"))))
        val renamedOrders = listOf(todayOrder.copy(campaignNames = listOf("B團")))
        val renamedCampaigns = listOf(makeCampaign("B團"))

        // When
        orderSource.succeed(renamedOrders, changeSequence = 1)
        testScope.testScheduler.runCurrent()
        campaignSource.succeed(renamedCampaigns, changeSequence = 1)

        // Then
        expectLedger(renamedOrders, renamedCampaigns)
        receiveAnalytics(todayAnalytics.copy(campaignRanks = listOf(makeSoleRank("B團"))))
    }

    /** 驗證第一次讀取開團就失敗時訂單的統計照常顯示，畫面再次出現時兩個查詢都重新讀取 */
    @Test
    fun results_開團讀取失敗_統計照常顯示而且再次出現時重新讀取() = testInsights {
        // Given
        val orders = listOf(todayOrder.copy(campaignNames = listOf("A團")))
        send(Started)
        orderSource.succeed(orders, changeSequence = 0)
        campaignSource.fail(changeSequence = 0)
        expectLedger(orders, isCampaignReadFailed = true)
        expectReadFault("campaigns，DatabaseUnavailable")
        receiveAnalytics(todayAnalytics)

        // When
        send(InsightsIntent.ScreenAppeared) { copy(inputs = inputs.copy(isReloadNeeded = false)) }
        receiveAnalytics(todayAnalytics)

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
        val campaigns = listOf(makeCampaign("A團"))
        campaignSource.succeed(campaigns, changeSequence = 0)
        expectLedger(orders, campaigns)
        receiveAnalytics(todayAnalytics.copy(campaignRanks = listOf(makeSoleRank("A團"))))
    }

    /** 驗證讀到過開團之後再讀取失敗時，以新的訂單搭配上一次讀到的開團計算 */
    @Test
    fun results_讀到開團後又讀取失敗_沿用上一次的開團() = testInsights {
        // Given
        val campaigns = listOf(makeCampaign("A團"))
        send(Started)
        receiveLedger(listOf(todayOrder), campaigns)
        receiveAnalytics(todayAnalytics)
        val orders = listOf(todayOrder.copy(campaignNames = listOf("A團")))

        // When
        orderSource.succeed(orders, changeSequence = 1)
        campaignSource.fail(changeSequence = 1)

        // Then
        expectLedger(orders, campaigns, isCampaignReadFailed = true)
        expectReadFault("campaigns，DatabaseUnavailable")
        receiveAnalytics(todayAnalytics.copy(campaignRanks = listOf(makeSoleRank("A團"))))
    }

    /** 驗證兩個查詢序號不同時讀取失敗不回報意圖，但每一份失敗都記錄一次 */
    @Test
    fun results_序號不同的讀取失敗_只記錄不回報意圖() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)

        // When
        orderSource.fail(changeSequence = 1)
        testScope.testScheduler.runCurrent()
        campaignSource.fail(changeSequence = 2)

        // Then
        expectReadFault("orders，DatabaseUnavailable")
        expectReadFault("campaigns，DatabaseUnavailable")
    }

    /** 驗證第一次讀取就失敗時顯示讀取失敗，不是空狀態 */
    @Test
    fun results_第一次讀取失敗_顯示讀取失敗() = testInsights {
        // Given
        send(Started)

        // When / Then
        failFirstLoad()
    }

    /** 驗證顯示統計時重新讀取失敗，保留原本的統計 */
    @Test
    fun results_顯示統計時重新讀取失敗_保留統計() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)

        // When / Then
        failReload()
    }

    /** 驗證已經有統計時訂單重讀失敗，畫面再次出現時兩個查詢都重新讀取，讀到後換成新的統計 */
    @Test
    fun send_顯示統計時訂單重讀失敗後畫面再次出現_兩個查詢都重新讀取() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)
        failReload()

        // When
        send(InsightsIntent.ScreenAppeared) { copy(inputs = inputs.copy(isReloadNeeded = false)) }
        receiveAnalytics(todayAnalytics)

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
        receiveLedger(listOf(todayOrder.copy(chargedAmount = BigDecimal.fromInt(1500))))
        receiveAnalytics(
            todayAnalytics.copy(trend = makeTrend(monthLabels, "26/05" to "1500"), totalProfit = "1500"),
        )
    }

    /** 驗證訂單讀取失敗後重試，開團先讀完時維持載入中，不會拿舊的訂單失敗換回讀取失敗 */
    @Test
    fun results_重試時開團先讀完_維持載入中() = testInsights {
        // Given
        send(Started)
        failFirstLoad()
        send(InsightsIntent.RetryRequested) { reloading() }
        val campaigns = listOf(makeCampaign("A團"))

        // When
        campaignSource.succeed(campaigns, changeSequence = 0)
        testScope.testScheduler.runCurrent()

        // Then
        val orders = listOf(todayOrder)
        orderSource.succeed(orders, changeSequence = 0)
        expectLedger(orders, campaigns)
        receiveAnalytics(todayAnalytics)
    }

    /** 驗證顯示空狀態時重新讀取失敗，保留空狀態 */
    @Test
    fun results_顯示空狀態時重新讀取失敗_保留空狀態() = testInsights {
        // Given
        send(Started)
        receiveNoOrders()

        // When / Then
        failReload()
    }

    /** 驗證讀取失敗的紀錄只有查詢名稱與失敗的種類，沒有客戶名稱與金額 */
    @Test
    fun results_讀取失敗_紀錄只有失敗的種類() = testInsights {
        // Given
        send(Started)

        // When
        publishOrderFailure(
            orderSource,
            campaignSource,
            PersistenceFailure.DataCorruption(entity = "order", identifier = "Amy", field = "300"),
        )
        receive(InsightsLoadFailed) {
            copy(content = InsightsContent.Failed, inputs = inputs.copy(isReloadNeeded = true))
        }

        // Then
        expectReadFault("orders，DataCorruption")
    }

    /** 驗證第一次計算時曆法就無效時顯示讀取失敗，重試時不重新讀取，以現有內容重新計算 */
    @Test
    fun results_第一次計算時曆法無效_顯示讀取失敗而且重試時以現有內容重算() = testInsights {
        // Given
        calendarSource.settings = LedgerCalendarSettings(timeZoneId = "Asia/Taipei", firstWeekday = 0)
        send(Started)
        receiveLedger(listOf(todayOrder))
        receive(InsightsCalculationFailed) { copy(content = InsightsContent.Failed) }
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：CALCULATE，InvalidCalendar")
        calendarSource.settings = taipeiCalendar

        // When
        send(InsightsIntent.RetryRequested) { copy(content = InsightsContent.Loading) }

        // Then
        receiveAnalytics(todayAnalytics)
        assertEquals(0, orderSource.reloadCount)
        assertEquals(0, campaignSource.reloadCount)
    }

    // spectra-scenario: analytics-trend-comparison / A retry reads the orders again and uses the date of the retry
    // spectra-scenario: honest-state-feedback / Retry restores normal content
    /** 驗證隔天重試時回到載入中並重新讀取，讀到後以重試當時的日期計算 */
    @Test
    fun send_讀取失敗後隔天重試_重新讀取並以當時的日期計算() = testInsights {
        // Given
        send(Started)
        failFirstLoad()
        send(InsightsIntent.RangeSelected(InsightsRange.THIRTY_DAYS)) {
            copy(selectedRange = InsightsRange.THIRTY_DAYS)
        }
        clock.instant = taipeiTime("2026-05-13T09:00:00")

        // When
        send(InsightsIntent.RetryRequested) { reloading() }
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(
            todayAnalytics.copy(
                range = InsightsRange.THIRTY_DAYS,
                trend = makeTrend(dayLabels.drop(1) + "05/13", "05/12" to "1000"),
            ),
        )
    }

    // spectra-scenario: honest-state-feedback / Repeated failure does not loop
    /** 驗證重試後又失敗時顯示讀取失敗，不自己再讀一次 */
    @Test
    fun send_重試後又失敗_顯示讀取失敗而且不自動重試() = testInsights {
        // Given
        send(Started)
        failFirstLoad()
        send(InsightsIntent.RetryRequested) { reloading() }

        // When
        failFirstLoad()

        // Then
        testScope.testScheduler.runCurrent()
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
    }

    /** 驗證讀取失敗後切換分頁再回來時重新讀取而且沒有輸出，和重試相同 */
    @Test
    fun send_讀取失敗後畫面再次出現_重新讀取而且沒有輸出() = testInsights {
        // Given
        send(Started)
        failFirstLoad()

        // When
        send(InsightsIntent.ScreenAppeared) { reloading() }
        testScope.testScheduler.runCurrent()

        // Then
        expectOutputs()
        assertEquals(1, orderSource.reloadCount)
        assertEquals(1, campaignSource.reloadCount)
    }

    // spectra-scenario: shared-presentation-store / An order changes while another tab is on screen
    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證分頁不在畫面上時，訂單改變與回到前景都保留原本的統計；回到畫面才計算一次 */
    @Test
    fun results_分頁不在畫面上時訂單改變_回到畫面才計算一次() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)
        send(InsightsIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }

        // When
        val orders = listOf(todayOrder.copy(chargedAmount = BigDecimal.fromInt(400)))
        publishLedger(orderSource, campaignSource, orders)
        val ledger = StatisticsLedger(orders, emptyList())
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) {
            val tab = ResidentTabActivity(isVisible = false, isCalculationDeferred = true)
            copy(inputs = inputs.copy(ledger = ledger, tab = tab))
        }
        environment.send(AppEnvironmentEvent.FOREGROUND)
        receive(EnvironmentChanged)
        testScope.testScheduler.runCurrent()

        // Then
        send(InsightsIntent.TabVisibilityChanged(isVisible = true)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isCatchingUp = true)))
        }
        receiveAnalytics(
            todayAnalytics.copy(trend = makeTrend(monthLabels, "26/05" to "400"), totalProfit = "400"),
        )
    }

    // spectra-scenario: shared-presentation-store / The first content is computed off screen
    /** 驗證分頁不在畫面上而且還沒有統計時照常計算 */
    @Test
    fun results_分頁不在畫面上而且還沒有統計_照常計算() = testInsights {
        // Given
        send(Started)
        send(InsightsIntent.TabVisibilityChanged(isVisible = false)) {
            copy(inputs = inputs.copy(tab = ResidentTabActivity(isVisible = false)))
        }

        // When
        receiveLedger(listOf(todayOrder))

        // Then
        receiveAnalytics(todayAnalytics)
    }

    /** 驗證顯示統計時隔天畫面再次出現，以當時的日期重新計算，不必重新讀取 */
    @Test
    fun send_顯示統計時隔天畫面再次出現_以當時的日期重新計算() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)
        clock.instant = taipeiTime("2026-06-01T09:00:00")

        // When
        send(InsightsIntent.ScreenAppeared)

        // Then
        receiveAnalytics(
            todayAnalytics.copy(
                trend = makeTrend(monthLabels.drop(1) + "26/06", "26/05" to "1000"),
                heatmap = InsightsOrderHeatmap(
                    cells = listOf(InsightsHeatmapCell(week = 4, weekday = 1, orderCount = 1)),
                    maxCount = 1,
                ),
            ),
        )
        assertEquals(0, orderSource.reloadCount)
        assertEquals(0, campaignSource.reloadCount)
    }

    // spectra-scenario: analytics-trend-comparison / Insights follow a significant time change while on screen
    // spectra-scenario: analytics-trend-comparison / Insights follow a significant time change while on screen / midnight passes on the thirty-day range
    /** 驗證停在過去 30 天時跨過午夜，走勢最後一段改為隔日 */
    @Test
    fun events_跨過午夜的重大時間變更_走勢最後一段改為隔日() = testInsights {
        // Given
        val analytics = todayAnalytics.copy(
            range = InsightsRange.THIRTY_DAYS,
            trend = makeTrend(dayLabels, "05/12" to "1000"),
        )
        clock.instant = taipeiTime("2026-05-12T23:50:00")
        send(Started)
        send(InsightsIntent.RangeSelected(InsightsRange.THIRTY_DAYS)) {
            copy(selectedRange = InsightsRange.THIRTY_DAYS)
        }
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(analytics)

        // When
        clock.instant = taipeiTime("2026-05-13T00:00:00")
        environment.send(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)

        // Then
        receive(EnvironmentChanged)
        receiveAnalytics(analytics.copy(trend = makeTrend(dayLabels.drop(1) + "05/13", "05/12" to "1000")))
    }

    // spectra-scenario: shared-presentation-store / Changing the time zone
    /** 驗證改時區並收到重大時間變更後，立刻以新時區劃分日期 */
    @Test
    fun events_改時區後收到重大時間變更_以新時區計算() = testInsights {
        // Given
        val losAngeles = LedgerCalendarSettings(timeZoneId = "America/Los_Angeles", firstWeekday = 1)
        val analytics = todayAnalytics.copy(
            range = InsightsRange.THIRTY_DAYS,
            trend = makeTrend(dayLabels, "05/12" to "1000"),
        )
        send(Started)
        send(InsightsIntent.RangeSelected(InsightsRange.THIRTY_DAYS)) {
            copy(selectedRange = InsightsRange.THIRTY_DAYS)
        }
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(analytics)

        // When
        calendarSource.settings = losAngeles
        environment.send(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)

        // Then
        receive(EnvironmentChanged)
        receiveAnalytics(
            analytics.copy(
                trend = makeTrend(listOf("04/12") + dayLabels.dropLast(1), "05/11" to "1000"),
                heatmap = InsightsOrderHeatmap(
                    cells = listOf(InsightsHeatmapCell(week = 7, weekday = 0, orderCount = 1)),
                    maxCount = 1,
                ),
            ),
            calendarSettings = losAngeles,
        )
    }

    /** 驗證 App 回到前景時也重新計算 */
    @Test
    fun events_回到前景_重新計算() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)

        // When
        environment.send(AppEnvironmentEvent.FOREGROUND)

        // Then
        receive(EnvironmentChanged)
        receiveAnalytics(todayAnalytics)
    }

    /** 驗證平台回報無效的曆法時記錄一次，沿用上一次有效的時區，不改用 UTC */
    @Test
    fun events_曆法設定無效_沿用上一次的時區() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)

        // When
        calendarSource.settings = LedgerCalendarSettings(timeZoneId = "Asia/Nowhere", firstWeekday = 1)
        environment.send(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)

        // Then
        receive(EnvironmentChanged)
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：CALCULATE，InvalidCalendar")
        receiveAnalytics(todayAnalytics)
    }

    // spectra-scenario: campaign-analytics-surfaces / Navigate from the insights ranking
    /** 驗證點選毛利排行的開團，送出一次前往該開團詳情的輸出，狀態不變 */
    @Test
    fun send_點選開團_輸出前往該開團的詳情() = testInsights {
        // Given
        send(Started)
        receiveLedger(listOf(todayOrder.copy(campaignNames = listOf("A團"))), listOf(makeCampaign("A團")))
        receiveAnalytics(todayAnalytics.copy(campaignRanks = listOf(makeSoleRank("A團"))))

        // When
        send(InsightsIntent.CampaignTapped("A團"))

        // Then
        expectOutputs(InsightsOutput.Navigate(Destination.CampaignDetail("A團-id")))
    }

    // spectra-scenario: campaign-analytics-surfaces / The selected campaign no longer exists
    /** 驗證點選的開團已經不在帳本裡時，送出一次前往開團清單的輸出 */
    @Test
    fun send_點選已不存在的開團_輸出前往開團清單() = testInsights {
        // Given
        send(Started)

        // When
        send(InsightsIntent.CampaignTapped("A團"))

        // Then
        expectOutputs(InsightsOutput.Navigate(Destination.AllCampaigns))
    }

    /** 驗證點選類別排行的類別，送出一次前往該類別訂單的輸出 */
    @Test
    fun send_點選類別_輸出前往該類別的訂單() = testInsights {
        // Given
        send(Started)

        // When
        send(InsightsIntent.CategoryTapped("票券"))

        // Then
        expectOutputs(InsightsOutput.Navigate(Destination.OrdersOfCategory("票券")))
    }

    /** 驗證計算丟出例外時回報錯誤並顯示讀取失敗，不把金額當成 0；訂閱仍在，訂單修正後照常顯示 */
    @Test
    fun results_金額超過可以讀回的位數_顯示讀取失敗而且修正後照常顯示() = testInsights {
        // Given
        val unreadableOrder = todayOrder.copy(chargedAmount = BigDecimal.parseString("1" + "0".repeat(38)))
        send(Started)

        // When
        receiveLedger(listOf(unreadableOrder))

        // Then
        expectFault(StoreFaultKind.EFFECT_FAILED)
        receive(InsightsCalculationFailed) { copy(content = InsightsContent.Failed) }
        receiveLedger(listOf(todayOrder))
        receiveAnalytics(todayAnalytics)
    }

    /** 驗證前一次計算還沒完成就改選期間時，即使舊的計算較晚完成，畫面仍是新期間的結果 */
    @Test
    fun send_舊的計算較晚完成_畫面是新期間的結果() = runTest {
        // 不用 `StoreTester`：它的兩個派送器用同一個排程器，無法讓舊的計算排在新的之後完成
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openStore(
            StoreRuntime(
                mainDispatcher = StandardTestDispatcher(testScheduler),
                computeDispatcher = computeDispatcher,
                isMainThread = { true },
                faultReporter = RecordingFaultReporter(),
            ),
        )
        publishLedger(orderSource, campaignSource, listOf(todayOrder))
        testScheduler.runCurrent()
        store.send(InsightsIntent.RangeSelected(InsightsRange.THIRTY_DAYS))
        testScheduler.runCurrent()
        val heldComputations = computeDispatcher.heldCount

        // When
        computeDispatcher.runNewestFirst()
        testScheduler.runCurrent()

        // Then
        assertEquals(2, heldComputations)
        assertEquals(
            todayAnalytics.copy(
                range = InsightsRange.THIRTY_DAYS,
                trend = makeTrend(dayLabels, "05/12" to "1000"),
            ),
            store.state.value.content,
        )
        store.close()
        testScheduler.runCurrent()
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證補算還沒完成時畫面出現不重新啟動計算，完成之後畫面出現照常重新計算 */
    @Test
    fun send_補算中畫面出現_完成前不重新啟動計算() = runTest {
        // 不用 `StoreTester`：要讓計算停在完成之前
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = false))
        publishProfit(400)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(InsightsIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)

        // When
        finishHeldComputations(computeDispatcher)
        store.send(InsightsIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals("400", totalProfitOf(store))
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
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = false))
        publishProfit(400)
        publishOrderFailure(orderSource, campaignSource)
        testScheduler.runCurrent()
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(InsightsIntent.ScreenAppeared)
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
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = false))
        publishProfit(400)

        // When
        store.send(InsightsIntent.ScreenAppeared)
        testScheduler.runCurrent()
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        finishHeldComputations(computeDispatcher)
        assertEquals("400", totalProfitOf(store))
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算還沒完成時使用者要求重試，重新啟動計算 */
    @Test
    fun send_補算中要求重試_重新啟動計算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = false))
        publishProfit(400)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        store.send(InsightsIntent.RetryRequested)
        testScheduler.runCurrent()

        // Then
        assertEquals(2, computeDispatcher.heldCount)
        finishHeldComputations(computeDispatcher)
        assertEquals("400", totalProfitOf(store))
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
        publishProfit(400)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = false))

        // When
        finishHeldComputations(computeDispatcher)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // Then
        assertEquals("400", totalProfitOf(store))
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
        publishProfit(400)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = false))

        // When
        publishProfit(500)
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals("1000", totalProfitOf(store))

        // When
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // Then
        assertEquals("500", totalProfitOf(store))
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
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = false))
        val unreadableOrder = todayOrder.copy(chargedAmount = BigDecimal.parseString("1" + "0".repeat(38)))
        publishLedger(orderSource, campaignSource, listOf(unreadableOrder))
        testScheduler.runCurrent()
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)

        // When
        store.send(InsightsIntent.ScreenAppeared)
        testScheduler.runCurrent()

        // Then
        assertEquals(1, computeDispatcher.heldCount)
        assertEquals("1000", totalProfitOf(store))
        assertEquals(listOf(StoreFaultKind.EFFECT_FAILED), reporter.faults.map { it.kind })
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證補算還沒完成時訂單全部刪除，直接換成空狀態並結束補算 */
    @Test
    fun results_補算中訂單清空_換成空狀態並結束補算() = runTest {
        // Given
        val computeDispatcher = HeldDispatcher()
        val store = openHeldStore(computeDispatcher)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = false))
        publishProfit(400)
        store.send(InsightsIntent.TabVisibilityChanged(isVisible = true))
        testScheduler.runCurrent()

        // When
        publishLedger(orderSource, campaignSource, emptyList())
        testScheduler.runCurrent()

        // Then
        assertEquals(InsightsContent.Empty, store.state.value.content)
        assertEquals(ResidentTabActivity(), store.state.value.inputs.tab)
        store.close()
        testScheduler.runCurrent()
    }

    /** 驗證建立 Store 後不必送意圖就開始讀取，期間是過去 12 個月，關閉後停止訂閱 */
    @Test
    fun makeInsightsStore_建立後_立刻開始讀取() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式
        // Given
        val reporter = RecordingFaultReporter()

        // When
        val store = openStore(makeTestRuntime(reporter))
        publishLedger(orderSource, campaignSource, emptyList())
        testScheduler.runCurrent()
        val subscribersWhileOpen = listOf(orderSource.subscriberCount, campaignSource.subscriberCount)
        val state = store.state.value
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(1, 1), subscribersWhileOpen)
        assertEquals(InsightsRange.TWELVE_MONTHS, state.selectedRange)
        assertEquals(InsightsContent.Empty, state.content)
        assertEquals(listOf(0, 0), listOf(orderSource.subscriberCount, campaignSource.subscriberCount))
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /**
     * 以窮舉的方式測試分析頁的 reducer
     *
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testInsights(
        body: suspend StoreTester<InsightsState, InsightsIntent, InsightsOutput>.() -> Unit,
    ): TestResult = testStore(
        makeReducer = {
            InsightsReducer(
                orders = orderSource,
                campaigns = campaignSource,
                environmentEvents = AppEnvironmentEventBus(environment, backgroundScope),
                clock = clock,
                calendarSource = calendarSource,
                nameCollator = collator,
            )
        },
        runningEffects = setOf<EffectKey>(
            InsightsEffectKey.OBSERVE_LEDGER,
            InsightsEffectKey.OBSERVE_ENVIRONMENT,
        ),
        body = body,
    )

    /**
     * 以建立 Store 的函式建立分析頁的 Store
     *
     * @param runtime 執行環境
     * @return 已經開始讀取的 Store
     */
    private fun TestScope.openStore(runtime: StoreRuntime): Store<InsightsState, InsightsIntent, InsightsOutput> =
        makeInsightsStore(
            runtime = runtime,
            orders = orderSource,
            campaigns = campaignSource,
            environmentEvents = AppEnvironmentEventBus(environment, backgroundScope),
            clock = clock,
            calendarSource = calendarSource,
            nameCollator = collator,
        )

    /**
     * 建立已經顯示 [todayOrder] 統計的 Store，之後的計算停在完成之前
     *
     * @param computeDispatcher 暫停計算的派送器
     * @param reporter 記錄錯誤的物件
     * @return 所在分頁在畫面上的 Store
     */
    private fun TestScope.openHeldStore(
        computeDispatcher: HeldDispatcher,
        reporter: RecordingFaultReporter = RecordingFaultReporter(),
    ): Store<InsightsState, InsightsIntent, InsightsOutput> {
        val store = openStore(makeTestRuntime(reporter, computeDispatcher = computeDispatcher))
        publishLedger(orderSource, campaignSource, listOf(todayOrder))
        testScheduler.runCurrent()
        finishHeldComputations(computeDispatcher)
        return store
    }

    /**
     * 帳本改成只有一筆指定收款的 [todayOrder]，並處理到計算啟動
     *
     * @param amount 收款金額
     */
    private fun TestScope.publishProfit(amount: Int) {
        val order = todayOrder.copy(chargedAmount = BigDecimal.fromInt(amount))
        publishLedger(orderSource, campaignSource, listOf(order))
        testScheduler.runCurrent()
    }

    /**
     * 目前顯示的期間淨獲利
     *
     * @param store 已經顯示統計的 Store
     * @return 淨獲利
     */
    private fun totalProfitOf(store: Store<InsightsState, InsightsIntent, InsightsOutput>): String =
        (store.state.value.content as InsightsContent.Analytics).totalProfit

    /**
     * 兩個查詢以同一個序號讀到內容，並說明收到的意圖；計算的結果另外以 [receiveAnalytics] 說明
     *
     * @param orders 查詢讀到的訂單，至少一筆
     * @param campaigns 查詢讀到的開團
     */
    private fun StoreTester<InsightsState, InsightsIntent, InsightsOutput>.receiveLedger(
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
    private fun StoreTester<InsightsState, InsightsIntent, InsightsOutput>.expectLedger(
        orders: List<LedgerOrder>,
        campaigns: List<Campaign> = emptyList(),
        isCampaignReadFailed: Boolean = false,
    ) {
        val ledger = StatisticsLedger(orders, campaigns)
        receive(LedgerReceived(ledger, isCampaignReadFailed)) {
            copy(inputs = inputs.copy(ledger = ledger, isReloadNeeded = isCampaignReadFailed))
        }
    }

    /** 兩個查詢讀到空的內容，並說明換成空狀態 */
    private fun StoreTester<InsightsState, InsightsIntent, InsightsOutput>.receiveNoOrders() {
        val orders = emptyList<LedgerOrder>()
        publishLedger(orderSource, campaignSource, orders)
        val ledger = StatisticsLedger(orders, emptyList())
        receive(LedgerReceived(ledger, isCampaignReadFailed = false)) {
            copy(content = InsightsContent.Empty, inputs = inputs.copy(ledger = ledger))
        }
    }

    /**
     * 說明計算完成後顯示的統計
     *
     * @param expected 預期的統計
     * @param calendarSettings 預期採用的曆法設定
     */
    private fun StoreTester<InsightsState, InsightsIntent, InsightsOutput>.receiveAnalytics(
        expected: InsightsContent.Analytics,
        calendarSettings: LedgerCalendarSettings = taipeiCalendar,
    ) {
        receive(AnalyticsCalculated(expected, calendarSettings)) {
            val tab = inputs.tab.finishingCatchUp()
            copy(content = expected, inputs = inputs.copy(calendarSettings = calendarSettings, tab = tab))
        }
    }

    /** 還沒有內容時讓訂單讀取失敗，並說明顯示讀取失敗 */
    private fun StoreTester<InsightsState, InsightsIntent, InsightsOutput>.failFirstLoad() {
        publishOrderFailure(orderSource, campaignSource)
        receive(InsightsLoadFailed) {
            copy(content = InsightsContent.Failed, inputs = inputs.copy(isReloadNeeded = true))
        }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /** 已經有內容時讓訂單重新讀取失敗，並說明內容不變 */
    private fun StoreTester<InsightsState, InsightsIntent, InsightsOutput>.failReload() {
        publishOrderFailure(orderSource, campaignSource)
        receive(InsightsLoadFailed) { copy(inputs = inputs.copy(isReloadNeeded = true)) }
        expectFault(StoreFaultKind.LOAD_FAILED)
    }

    /**
     * 說明下一個訂閱帳本時記下的讀取失敗
     *
     * @param code 查詢名稱與失敗的種類
     */
    private fun StoreTester<InsightsState, InsightsIntent, InsightsOutput>.expectReadFault(code: String) {
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：OBSERVE_LEDGER，$code")
    }

    /**
     * 讀取失敗後重新讀取時的狀態
     *
     * @return 回到載入中，並清掉要重新讀取的標記
     */
    private fun InsightsState.reloading(): InsightsState =
        copy(content = InsightsContent.Loading, inputs = inputs.copy(isReloadNeeded = false))

    /**
     * 預期的毛利排行只有一團，毛利是 [todayOrder] 的 1000 元
     *
     * @param name 開團名稱
     * @return 第一名的 [InsightsCampaignRankItem]
     */
    private fun makeSoleRank(name: String) =
        InsightsCampaignRankItem(id = "$name-id", rank = 1, campaignName = name, profit = "1000", ratio = 1.0)

    /**
     * 預期的走勢
     *
     * @param labels 每一段的標籤，由舊到新
     * @param profits 標籤與那一段的淨獲利；沒有列出的段是 0
     * @return 每個標籤一段
     */
    private fun makeTrend(labels: List<String>, vararg profits: Pair<String, String>): List<InsightsTrendItem> {
        val profitByLabel = profits.toMap()
        return labels.map { InsightsTrendItem(label = it, profit = profitByLabel[it] ?: "0") }
    }
}
