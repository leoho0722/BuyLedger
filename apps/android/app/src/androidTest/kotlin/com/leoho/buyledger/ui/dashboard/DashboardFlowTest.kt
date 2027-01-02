package com.leoho.buyledger.ui.dashboard

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.DpRect
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.debugsupport.LedgerQueryTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedQueryFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.assertCenteredAtMaxWidth
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.testing.openSettings
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.ui.app.coordinator
import com.leoho.buyledger.ui.app.hasTabBadge
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.MonthOverMonthStyle
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatMonthOverMonth
import com.leoho.buyledger.ui.format.formatProgress
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.AppTab
import com.leoho.buyledger.ui.orders.customerNameLabel
import com.leoho.buyledger.ui.orders.openFormPicker
import com.leoho.buyledger.ui.orders.topScreen
import com.leoho.buyledger.ui.orders.waitForFocusedForm
import com.leoho.buyledger.ui.orders.waitForOrderCount
import kotlinx.coroutines.runBlocking
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.days

/** 測試總覽：開啟時的內容、讀取失敗與重試、KPI 的排列與數值，以及從總覽前往其他畫面 */
class DashboardFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "DashboardFlowTest")

    /** 訂單的讀取回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 放行還在等待的讀取，行程才能結束 */
    @AfterTest
    fun tearDown() {
        gate.release()
    }

    // spectra-scenario: campaign-analytics-surfaces / Card lists ongoing campaigns
    // spectra-scenario: campaign-analytics-surfaces / The overview shows ongoing campaigns on a cold launch
    /** 驗證開啟 App 後停在總覽，就列出進行中的開團、到貨與收款的進度，已收單的不列 */
    @Test
    fun launch_有進行中開團_開團卡列出開團() {
        // When
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)

        // Then
        screen.waitForText(R.string.dashboard_overview_label_active_campaigns)
        val locale = screen.locale
        val summary = screen.activity.resources.getQuantityString(
            R.plurals.dashboard_overview_label_campaign_order_summary,
            3,
            "3",
            formatTwd("16780", locale),
        )
        composeRule.onNode(hasText(SeedFixtures.Campaigns.KOREA_NAME) and hasText(summary)).assertExists()
        assertPair(screen, R.string.campaigns_list_label_arrived, formatProgress(done = 0, total = 3))
        assertPair(screen, R.string.orders_detail_label_payment, formatTwd("11800", locale))
        assertFalse(screen.isShown(SeedFixtures.Campaigns.JAPAN_NAME), "列出已收單的開團")
    }

    // spectra-scenario: android-app / A campaign passes its close date before its tab is opened
    /** 驗證結單日是昨天的開團，開啟 App 後停在總覽就會停止收單，總覽不再列出它 */
    @Test
    fun launch_開團的結單日是昨天_停在總覽就停止收單而且不再列出() {
        // When
        // 種子的結單日是寫入之後的第 7 天
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS, elapsed = 8.days)
        screen.waitForText(R.string.dashboard_overview_label_recent_orders)
        composeRule.waitUntil("帳本裡的開團停止收單", TIMEOUT_MILLIS) {
            runBlocking { app.process.campaignStatus(SeedFixtures.Campaigns.KOREA_ID) } == CampaignStatus.CLOSED
        }

        // Then
        screen.waitUntilGone(SeedFixtures.Campaigns.KOREA_NAME)
        assertFalse(screen.isShown(screen.string(R.string.dashboard_overview_label_active_campaigns)))
        assertEquals(AppTab.DASHBOARD, screen.coordinator.selectedTab)
    }

    // spectra-scenario: campaign-analytics-surfaces / Card hidden when none ongoing
    /** 驗證沒有開團時不顯示開團卡，其他內容照常顯示 */
    @Test
    fun launch_沒有開團_不顯示開團卡() {
        // When
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)

        // Then
        screen.waitForText(R.string.dashboard_overview_label_recent_orders)
        assertFalse(screen.isShown(screen.string(R.string.dashboard_overview_label_active_campaigns)))
    }

    /** 驗證沒有任何訂單時說明如何開始，不顯示數值是 0 的統計 */
    @Test
    fun launch_沒有訂單_顯示建立第一筆訂單() {
        // When
        val screen = app.launch(SeedProfile.EMPTY)

        // Then
        screen.waitForText(R.string.dashboard_overview_label_welcome_buyledger)
        assertTrue(screen.isShown(screen.string(R.string.dashboard_overview_label_create_first_order)))
        assertFalse(screen.isShown(screen.string(R.string.dashboard_overview_label_month_net)))
    }

    /** 驗證最上面的日期是注入的今天，近期訂單最新的一筆是四天前的訂單 */
    @Test
    fun launch_指定現在的時間_日期副標題與最新訂單相符() {
        // When
        val screen = app.launch(SeedProfile.FULL_ORDERS)

        // Then
        screen.waitForText(R.string.dashboard_overview_label_recent_orders)
        val today = SeedFixtures.NOW
        assertTrue(screen.isShown(dateText(screen, today.toEpochMilliseconds(), DateStyle.OVERVIEW)))
        val latest = dateText(screen, today.minus(4.days).toEpochMilliseconds(), DateStyle.MONTH_DAY)
        composeRule.onNode(hasText("林書宇") and hasText(latest)).assertExists("最新的訂單不是 $latest")
    }

    // spectra-scenario: campaign-analytics-surfaces / Retrying after a failed first load shows the data
    // spectra-scenario: honest-state-feedback / Dashboard surfaces an order load failure
    // spectra-scenario: honest-state-feedback / Retry restores normal content
    /** 驗證第一次讀取失敗時說明原因並提供重試，重試成功後換成近期訂單 */
    @Test
    fun retry_第一次讀取失敗_重試後顯示近期訂單() {
        // Given
        val screen = launchFailingOnce()

        // When
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText(R.string.dashboard_overview_label_recent_orders)
        assertTrue(screen.isShown("Mika 周"), "畫面上的文字：${screen.texts}")
        assertFalse(screen.isShown(screen.string(R.string.orders_general_message_orders_load_failed)))
    }

    // spectra-scenario: campaign-analytics-surfaces / Opening the orders tab after a failed first load requests the orders again
    /** 驗證總覽第一次讀取失敗後，不按重試就到訂單分頁，清單會自己再讀一次並列出訂單 */
    @Test
    fun openOrders_第一次讀取失敗_清單重新讀取並列出訂單() {
        // Given
        val screen = launchFailingOnce()

        // When
        screen.openOrders()

        // Then
        screen.waitForOrderCount(3)
    }

    // spectra-scenario: dynamic-type-adaptation / Standard sizes use the common content arrangements
    /** 驗證標準字級時 KPI 是兩欄兩列，區塊依序是日期、摘要、KPI、開團與近期訂單 */
    @Test
    fun layout_標準字級_KPI兩欄而且區塊順序固定() {
        // Given
        val screen = launchWithCampaigns()

        // When
        val (revenue, cost, margin, activeOrders) = kpiBounds(screen)

        // Then
        assertEquals(revenue.top, cost.top)
        assertEquals(margin.top, activeOrders.top)
        assertEquals(revenue.left, margin.left)
        assertEquals(cost.left, activeOrders.left)
        assertTrue(revenue.right <= cost.left, "營業額與成本重疊")
        assertTrue(revenue.bottom <= margin.top, "兩列 KPI 重疊")
        assertSectionOrder(screen, firstKpi = revenue, lastKpi = activeOrders)
        assertKpiValues(screen)
    }

    // spectra-scenario: dynamic-type-adaptation / Key metric grid collapses to one column
    /** 驗證字級放大到兩倍時 KPI 改成一欄，順序不變，四項數值都讀得到 */
    @Test
    fun layout_字級兩倍_KPI單欄而且數值可以讀出() {
        // Given
        val screen = launchWithCampaigns()

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.dashboard_overview_label_active_campaigns)

        // Then
        val bounds = kpiBounds(screen)
        assertEquals(1, bounds.map { it.left }.distinct().size, "KPI 不是一欄：$bounds")
        for ((upper, lower) in bounds.zipWithNext()) {
            assertTrue(upper.bottom <= lower.top, "KPI 的順序不對：$bounds")
        }
        assertSectionOrder(screen, firstKpi = bounds.first(), lastKpi = bounds.last())
        assertKpiValues(screen)
    }

    /** 驗證放大字級只改變排列，四項 KPI 的數值完全相同 */
    @Test
    fun kpi_標準與兩倍字級_四項數值相同() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.waitForText(R.string.dashboard_overview_label_month_net)
        val values = kpiLabels(screen).map(composeRule::valueOf)

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.dashboard_overview_label_month_net)

        // Then
        assertEquals(values, kpiLabels(screen).map(composeRule::valueOf))
    }

    // spectra-scenario: analytics-trend-comparison / No prior comparison
    /** 驗證上個月沒有訂單時，四項裡和上月比較的三項都說明無法比較，不顯示成 0% */
    @Test
    fun kpi_上個月沒有訂單_顯示沒有比較() {
        // When
        val screen = launchWithCampaigns()

        // Then
        val unavailable = formatMonthOverMonth(change = null, MonthOverMonthStyle.SIGNED_PERCENT)
        kpiLabels(screen).dropLast(1).forEach { label ->
            composeRule.onNode(hasText(label) and hasText(unavailable)).assertExists("$label 沒有說明無法比較")
        }
    }

    /** 驗證在設定頁改過月目標之後，回到總覽顯示新的目標 */
    @Test
    fun monthlyGoal_在設定頁修改_總覽顯示新目標() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.waitForText(R.string.dashboard_overview_label_month_net)
        assertGoal(screen, "80000")
        screen.openSettings()
        val goalLabel = screen.string(R.string.dashboard_overview_label_goal_amount)

        // When
        screen.replaceText(goalLabel, "90000")
        screen.pressImeAction(goalLabel)
        screen.openTab(AppTab.DASHBOARD)

        // Then
        screen.waitForText(R.string.dashboard_overview_label_month_net)
        assertGoal(screen, "90000")
    }

    // spectra-scenario: system-component-preference / Progress view announces its value
    /** 驗證本月淨獲利達月目標一半時，朗讀得到的文字寫出 50%；進度條只是裝飾 */
    @Test
    fun open_本月獲利達月目標一半_文字顯示百分之五十() {
        // Given
        // 種子的本月淨獲利為 11,390，目標設為兩倍
        val goal = mapOf(PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY to 22_780.0)

        // When
        val screen = app.launch(SeedProfile.INSIGHTS_RANGE, preferences = goal)
        screen.waitForText(R.string.dashboard_overview_label_month_net)

        // Then
        val text = "50% / ${formatTwd("22780", screen.locale)}"
        composeRule.onNode(hasText(text, substring = true)).assertExists("總覽沒有顯示 $text")
    }

    /** 驗證從總覽建立第一筆訂單時，表單使用偏好的幣別，而且四個商品類別都可以選 */
    @Test
    fun createFirstOrder_預設幣別是日圓_表單是日圓而且列出主檔類別() {
        // Given
        val screen = app.launch(
            SeedProfile.LOOKUPS_ONLY,
            preferences = mapOf(PreferencesCodec.DEFAULT_CURRENCY_KEY to "JPY"),
        )
        screen.waitForText(R.string.dashboard_overview_label_create_first_order)

        // When
        screen.click(screen.string(R.string.dashboard_overview_label_create_first_order))
        screen.waitForFocusedForm()

        // Then
        val currencyLabel = screen.string(R.string.orders_edit_label_currency)
        composeRule.onNode(hasText(currencyLabel) and hasStateDescription("JPY")).assertExists("幣別不是日圓")
        screen.openFormPicker(R.string.orders_list_label_item_category, R.string.orders_list_label_category1)
        val missing = SeedFixtures.Lookups.CATEGORIES.filterNot(screen::isShown)
        assertEquals(emptyList(), missing)
    }

    /** 驗證查看全部切換到訂單分頁，清單沒有任何篩選 */
    @Test
    fun viewAll_點擊查看全部_訂單分頁列出全部訂單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.waitForText(R.string.dashboard_overview_label_view_all)

        // When
        screen.scrollAndClick(screen.string(R.string.dashboard_overview_label_view_all))

        // Then
        screen.waitForOrderCount(8)
        assertEquals(AppScreenKey.OrderList, screen.topScreen)
    }

    // spectra-scenario: campaign-analytics-surfaces / Navigate from the dashboard card
    /** 驗證點擊進行中的開團後，切換到開團分頁並顯示它的詳情 */
    @Test
    fun openCampaign_點擊開團卡的一列_顯示開團詳情() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        screen.waitForText(SeedFixtures.Campaigns.KOREA_NAME)

        // When
        screen.scrollAndClick(SeedFixtures.Campaigns.KOREA_NAME)

        // Then
        screen.waitForDescription(screen.string(R.string.action_back))
        assertEquals(AppScreenKey.CampaignDetail(SeedFixtures.Campaigns.KOREA_ID), screen.topScreen)
    }

    /** 驗證橫向時總覽可以捲動，營業額能完整出現在畫面上 */
    @Test
    fun rotate_橫向_可以捲到營收KPI而且在視窗內() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        screen.waitForText(R.string.dashboard_overview_label_active_campaigns)

        // When
        screen.rotate()
        screen.waitForText(R.string.dashboard_overview_label_active_campaigns)
        val revenue = composeRule.valueNode(screen.string(R.string.dashboard_overview_label_revenue)).performScrollTo()

        // Then
        revenue.assertIsDisplayed()
        val node = revenue.fetchSemanticsNode()
        assertEquals(node.size.height.toFloat(), node.boundsInRoot.height, absoluteTolerance = 1f, "營業額只露出一部分")
        assertEquals(node.size.width.toFloat(), node.boundsInRoot.width, absoluteTolerance = 1f, "營業額超出左右邊緣")
    }

    /** 驗證視窗比內容的最大寬度還寬時，KPI 限制寬度，而且在畫面中間 */
    @Test
    fun rotate_橫向比內容寬_KPI限制寬度並置中() {
        // Given
        val screen = launchWithCampaigns()

        // When
        screen.rotate()
        screen.waitForText(R.string.dashboard_overview_label_active_campaigns)

        // Then
        // 營業額在左邊，成本在右邊
        val (revenue, cost) = kpiLabels(screen)
            .take(2)
            .map {
                composeRule
                    .valueNode(it)
                    .performScrollTo()
                    .fetchSemanticsNode()
                    .boundsInWindow
            }
        screen.assertCenteredAtMaxWidth(revenue.copy(right = cost.right))
    }

    /** 驗證有進行中的訂單時，總覽顯示筆數，只有訂單分頁顯示徽章 */
    @Test
    fun activeOrders_有進行中的訂單_訂單分頁顯示徽章() {
        // When
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.waitForText(R.string.dashboard_overview_label_active_orders)

        // Then
        assertEquals("4", composeRule.valueOf(screen.string(R.string.dashboard_overview_label_active_orders)))
        assertEquals(listOf(AppTab.ORDERS), AppTab.entries.filter { composeRule.hasTabBadge(screen, it) })
    }

    /** 驗證訂單都已結束時，總覽的進行中筆數是 0，訂單分頁沒有徽章 */
    @Test
    fun activeOrders_沒有進行中的訂單_訂單分頁沒有徽章() {
        // When
        val screen = launchWithCampaigns()

        // Then
        assertEquals("0", composeRule.valueOf(screen.string(R.string.dashboard_overview_label_active_orders)))
        assertFalse(composeRule.hasTabBadge(screen, AppTab.ORDERS), "沒有進行中的訂單卻有徽章")
    }

    /**
     * 開啟 App，訂單只有第一次讀取失敗，等到總覽顯示失敗
     *
     * @return 顯示著讀取失敗的畫面
     */
    private fun launchFailingOnce(): ScreenDriver {
        gate.hold()
        val fault = ScriptedQueryFault(LedgerQueryTarget.ORDERS, times = 1, gate = gate)
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS, faults = LedgerFaults(query = fault))
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        gate.release()
        screen.waitForText(R.string.orders_general_message_orders_load_failed)
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)))
        return screen
    }

    /**
     * 開啟有開團與合併訂單的 App，等到總覽的統計算好
     *
     * @return 顯示著統計的畫面
     */
    private fun launchWithCampaigns(): ScreenDriver {
        val screen = app.launch(SeedProfile.REVENUE_ATTRIBUTION)
        screen.waitForText(R.string.dashboard_overview_label_active_campaigns)
        return screen
    }

    /**
     * 四項 KPI 的名稱
     *
     * @param screen 開著正式 App 的畫面
     * @return 依序是營業額、成本、毛利率與進行中訂單
     */
    private fun kpiLabels(screen: ScreenDriver): List<String> = listOf(
        R.string.dashboard_overview_label_revenue,
        R.string.orders_detail_label_cost,
        R.string.orders_detail_label_gross_margin,
        R.string.dashboard_overview_label_active_orders,
    ).map { screen.string(it) }

    /**
     * 四張 KPI 卡的範圍，捲到畫面外的部分也計入
     *
     * @param screen 顯示著統計的畫面
     * @return 順序和 [kpiLabels] 相同
     */
    private fun kpiBounds(screen: ScreenDriver): List<DpRect> =
        kpiLabels(screen).map { composeRule.valueNode(it).getUnclippedBoundsInRoot() }

    /**
     * 確認 `REVENUE_ATTRIBUTION` 的四項數值，只計入合併的結果
     *
     * @param screen 顯示著統計的畫面
     */
    private fun assertKpiValues(screen: ScreenDriver) {
        val locale = screen.locale
        val expected = listOf(formatTwd("18000", locale), formatTwd("11845", locale), "34.2%", "0")
        assertEquals(expected, kpiLabels(screen).map(composeRule::valueOf))
    }

    /**
     * 確認區塊由上而下的順序
     *
     * @param screen 顯示著統計的畫面
     * @param firstKpi 第一張 KPI 卡的範圍
     * @param lastKpi 最後一張 KPI 卡的範圍
     */
    private fun assertSectionOrder(
        screen: ScreenDriver,
        firstKpi: DpRect,
        lastKpi: DpRect,
    ) {
        val tops = listOf(
            composeRule.topOf(dateText(screen, SeedFixtures.NOW.toEpochMilliseconds(), DateStyle.OVERVIEW)),
            composeRule.topOf(screen.string(R.string.dashboard_overview_label_month_net)),
            firstKpi.top,
            lastKpi.bottom,
            composeRule.topOf(SeedFixtures.Campaigns.REVENUE_NAMES.first()),
            composeRule.topOf(screen.string(R.string.dashboard_overview_label_recent_orders)),
        )
        assertEquals(tops.sorted(), tops, "區塊的順序不對")
    }

    /**
     * 確認名稱與數值朗讀成一個元素
     *
     * @param screen 開著正式 App 的畫面
     * @param labelId 名稱的字串資源
     * @param value 已經格式化的數值
     */
    private fun assertPair(
        screen: ScreenDriver,
        labelId: Int,
        value: String,
    ) {
        val label = screen.string(labelId)
        composeRule.onNode(hasText(label) and hasText(value)).assertExists("$label 不是 $value")
    }

    /**
     * 確認總覽顯示的月目標，百分比不檢查
     *
     * @param screen 顯示著統計的畫面
     * @param goal 月目標的金額
     */
    private fun assertGoal(screen: ScreenDriver, goal: String) {
        val text = "/ ${formatTwd(goal, screen.locale)}"
        composeRule.onNode(hasText(text, substring = true)).assertExists("總覽沒有顯示 $text")
    }

    /**
     * 種子時區的日期文字
     *
     * @param screen 開著正式 App 的畫面
     * @param epochMillis 日期，Unix 毫秒
     * @param style 日期的樣式
     * @return 畫面會顯示的文字
     */
    private fun dateText(
        screen: ScreenDriver,
        epochMillis: Long,
        style: DateStyle,
    ): String = formatDate(epochMillis, style, SeedFixtures.TIME_ZONE, screen.locale)

    /** 測試共用的設定 */
    private companion object {

        /** 等待帳本更新的上限 */
        const val TIMEOUT_MILLIS = 10_000L
    }
}
