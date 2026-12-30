package com.leoho.buyledger.ui.insights

import androidx.annotation.StringRes
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.LedgerQueryTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedQueryFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.ui.dashboard.topOf
import com.leoho.buyledger.ui.dashboard.valueNode
import com.leoho.buyledger.ui.dashboard.valueOf
import com.leoho.buyledger.ui.designsystem.chart.ChartDefaults
import com.leoho.buyledger.ui.format.AmountSign
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.AppTab
import com.leoho.buyledger.ui.orders.filterEntryText
import com.leoho.buyledger.ui.orders.orderListState
import com.leoho.buyledger.ui.orders.topScreen
import com.leoho.buyledger.ui.orders.waitForOrderCount
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試分析：開啟時的內容、讀取失敗與重試、切換期間、卡片的順序與金額，以及從排行前往其他畫面 */
class InsightsFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "InsightsFlowTest")

    /** 訂單的讀取回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 放行還在等待的讀取，行程才能結束 */
    @AfterTest
    fun tearDown() {
        gate.release()
    }

    // spectra-scenario: campaign-analytics-surfaces / Insights shows the per-campaign ranking on a cold launch
    // spectra-scenario: campaign-analytics-surfaces / Profit ranking is shown
    /** 驗證開啟 App 後不經過開團分頁就到分析，毛利排行已經列出兩個開團 */
    @Test
    fun launch_直接開分析_毛利排行列出開團() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)

        // When
        openInsights(screen)

        // Then
        assertTrue(screen.isShown(screen.string(R.string.insights_chart_label_campaign_profit_ranking)))
        campaignRow(SeedFixtures.Campaigns.KOREA_NAME).assertExists()
        campaignRow(SeedFixtures.Campaigns.JAPAN_NAME).assertExists()
    }

    /** 驗證沒有任何訂單時說明資料還不夠分析，不顯示空的圖表 */
    @Test
    fun launch_沒有訂單_顯示空狀態() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)

        // When
        screen.openTab(AppTab.INSIGHTS)

        // Then
        screen.waitForText(R.string.insights_chart_label_not_enough_data_for_insights)
        assertFalse(screen.isShown(screen.string(R.string.insights_chart_label_category_ranking)))
        assertFalse(screen.isShown(screen.string(R.string.insights_chart_label_cost_structure)))
    }

    // spectra-scenario: honest-state-feedback / Insights surfaces an order load failure
    /** 驗證訂單讀取失敗時說明原因並提供重試，不顯示成資料不夠；重試成功後換成統計 */
    @Test
    fun retry_第一次讀取失敗_重試後顯示統計() {
        // Given
        gate.hold()
        val fault = ScriptedQueryFault(LedgerQueryTarget.ORDERS, times = 1, gate = gate)
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS, faults = LedgerFaults(query = fault))
        screen.openTab(AppTab.INSIGHTS)
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        gate.release()
        screen.waitForText(R.string.orders_general_message_orders_load_failed)
        assertFalse(screen.isShown(screen.string(R.string.insights_chart_label_not_enough_data_for_insights)))

        // When
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText(R.string.insights_chart_label_category_ranking)
        assertFalse(screen.isShown(screen.string(R.string.orders_general_message_orders_load_failed)))
    }

    /** 驗證沒有開團時依序是期間、走勢、類別、成本與熱度圖，沒有開團卡 */
    @Test
    fun layout_沒有開團_卡片順序固定而且沒有開團卡() {
        // Given
        val screen = app.launch(SeedProfile.INSIGHTS_RANGE)

        // When
        openInsights(screen)

        // Then
        assertFalse(screen.isShown(screen.string(R.string.insights_chart_label_campaign_profit_ranking)))
        assertOrder(
            screen.string(R.string.dashboard_overview_label_twelve_months),
            screen.string(R.string.insights_chart_label_twelve_month_net_profit),
            screen.string(R.string.insights_chart_label_category_ranking),
            screen.string(R.string.insights_chart_label_cost_structure),
            heatmapTitle(screen),
        )
    }

    /** 驗證有開團時，開團的毛利排行在成本結構與熱度圖之間 */
    @Test
    fun layout_有開團_開團卡在成本與熱度圖之間() {
        // Given
        val screen = app.launch(SeedProfile.REVENUE_ATTRIBUTION)

        // When
        openInsights(screen)

        // Then
        assertOrder(
            screen.string(R.string.insights_chart_label_twelve_month_net_profit),
            screen.string(R.string.insights_chart_label_category_ranking),
            screen.string(R.string.insights_chart_label_cost_structure),
            screen.string(R.string.insights_chart_label_campaign_profit_ranking),
            heatmapTitle(screen),
        )
    }

    /** 驗證依序選擇三個期間時，只有選到的期間是選取狀態，走勢的標題也跟著改變 */
    @Test
    fun selectRange_依序切換三個期間_選項是選取狀態() {
        // Given
        val screen = app.launch(SeedProfile.INSIGHTS_RANGE)
        openInsights(screen)

        ranges.forEach { (labelId, trendTitleId) ->
            // When
            screen.click(screen.string(labelId))

            // Then
            screen.waitForText(trendTitleId)
            rangeOption(screen, labelId).assertIsSelected()
            ranges.map { it.first }.minus(labelId).forEach { rangeOption(screen, it).assertIsNotSelected() }
        }
    }

    // spectra-scenario: campaign-analytics-surfaces / Range persists across navigating away and back
    /** 驗證選擇期間之後到其他分頁再回來，仍是選擇的期間 */
    @Test
    fun selectRange_到其他分頁再回來_期間不變() {
        // Given
        val screen = app.launch(SeedProfile.INSIGHTS_RANGE)
        openInsights(screen)
        screen.click(screen.string(R.string.insights_chart_label_six_months))
        screen.waitForText(R.string.insights_chart_label_six_month_net_profit)

        // When
        screen.openTab(AppTab.DASHBOARD)
        screen.waitForText(R.string.dashboard_overview_label_month_net)
        screen.openTab(AppTab.INSIGHTS)

        // Then
        screen.waitForText(R.string.insights_chart_label_six_month_net_profit)
        rangeOption(screen, R.string.insights_chart_label_six_months).assertIsSelected()
    }

    /** 驗證上一個期間沒有訂單時走勢說明沒有對照，不顯示成 0% */
    @Test
    fun trend_上一個期間沒有訂單_顯示沒有對照() {
        // Given
        val screen = app.launch(SeedProfile.REVENUE_ATTRIBUTION)

        // When
        openInsights(screen)

        // Then
        assertTrue(screen.isShown(screen.string(R.string.insights_chart_label_no_comparison)))
    }

    // spectra-scenario: campaign-analytics-surfaces / Merged order's revenue enters campaign aggregates through its sources
    /** 驗證合併後的訂單在總覽與走勢只計一次，類別與開團則計入來源訂單，兩邊的合計相同 */
    @Test
    fun profit_合併後的訂單_總覽趨勢類別與開團的獲利一致() {
        // Given
        val screen = app.launch(SeedProfile.REVENUE_ATTRIBUTION)
        screen.waitForText(R.string.dashboard_overview_label_month_net)
        val locale = screen.locale
        val overviewProfit = composeRule.valueOf(screen.string(R.string.dashboard_overview_label_month_net))

        // When
        openInsights(screen)

        // Then
        assertEquals(formatTwd("6155", locale, AmountSign.EXCEPT_ZERO), overviewProfit)
        assertTrue(screen.isShown(formatTwd("6155", locale)), "畫面上的文字：${screen.texts}")
        // 3,570 與 2,585 合計是 6,155
        val (beautyCampaign, clothingCampaign) = SeedFixtures.Campaigns.REVENUE_NAMES
        val ranks = listOf("1. 美妝", "2. 服飾", "1. $beautyCampaign", "2. $clothingCampaign")
        val expected = listOf("3570", "2585", "3570", "2585").map { formatTwd(it, locale) }
        assertEquals(expected, ranks.map(composeRule::valueOf))
    }

    // spectra-scenario: order-category-filter / Tapping a category row navigates and applies the filter
    /** 驗證點擊類別排行後切換到訂單分頁，只列出這個類別的訂單，篩選入口也顯示它 */
    @Test
    fun openCategory_點擊類別排行_訂單只剩這個類別() {
        // Given
        val category = SeedFixtures.Lookups.CATEGORIES.first()
        val screen = app.launch(SeedProfile.INSIGHTS_RANGE)
        openInsights(screen)

        // When
        screen.scrollAndClick("1. $category")

        // Then
        screen.waitForText(screen.filterEntryText(category))
        // 十二筆訂單輪流使用四個類別
        screen.waitForOrderCount(3)
        assertEquals(AppScreenKey.OrderList, screen.topScreen)
        assertEquals(setOf(category), screen.orderListState.selectedCategories)
    }

    // spectra-scenario: campaign-analytics-surfaces / Navigate from the insights ranking
    /** 驗證點擊開團排行後，切換到開團分頁並顯示它的詳情 */
    @Test
    fun openCampaign_點擊開團排行_顯示開團詳情() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        openInsights(screen)

        // When
        val title = checkNotNull(screen.texts.find { it.endsWith(SeedFixtures.Campaigns.KOREA_NAME) })
        screen.scrollAndClick(title)

        // Then
        screen.waitForDescription(screen.string(R.string.action_back))
        assertEquals(AppScreenKey.CampaignDetail(SeedFixtures.Campaigns.KOREA_ID), screen.topScreen)
    }

    /** 驗證橫向時分析可以捲動，第一名的類別與圈狀圖都能出現在畫面上 */
    @Test
    fun rotate_橫向_可以捲到類別排行與成本圖() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        openInsights(screen)

        // When
        screen.rotate()
        screen.waitForText(R.string.insights_chart_label_category_ranking)

        // Then
        // 類別排行在開團排行上面
        val topCategory = screen.texts.first { it.startsWith("1. ") }
        composeRule.valueNode(topCategory).performScrollTo().assertIsDisplayed()
        composeRule.onNode(isDonutChart(screen)).performScrollTo().assertIsDisplayed()
    }

    /**
     * 切換到分析分頁，等到統計算好
     *
     * @param screen 開著正式 App 的畫面，帳本裡有訂單
     */
    private fun openInsights(screen: ScreenDriver) {
        screen.openTab(AppTab.INSIGHTS)
        screen.waitForText(R.string.insights_chart_label_category_ranking)
    }

    /**
     * 期間的一個選項
     *
     * @param screen 顯示著統計的畫面
     * @param labelId 選項的字串資源
     * @return 唯一的選項
     */
    private fun rangeOption(screen: ScreenDriver, @StringRes labelId: Int): SemanticsNodeInteraction =
        composeRule.onNode(hasText(screen.string(labelId)) and hasClickAction())

    /**
     * 毛利排行裡一個開團的列，不指定名次
     *
     * @param name 開團名稱
     * @return 可以點擊的列
     */
    private fun campaignRow(name: String): SemanticsNodeInteraction =
        composeRule.onNode(hasText(name, substring = true) and hasClickAction())

    /**
     * 找出圈狀圖的條件，不指定類別的數量與金額
     *
     * @param screen 顯示著統計的畫面
     * @return 朗讀的說明是圈狀圖摘要的元素
     */
    private fun isDonutChart(screen: ScreenDriver): SemanticsMatcher {
        val resources = screen.activity.resources
        val summary = resources.getQuantityText(R.plurals.common_ui_accessibility_donut_chart_summary, 1).toString()
        // 還沒有填入數值，第一個數值之前的文字是固定的
        return hasContentDescription(summary.substringBefore('%'), substring = true)
    }

    /**
     * 熱度圖卡片的標題
     *
     * @param screen 開著正式 App 的畫面
     * @return 含有週數的標題
     */
    private fun heatmapTitle(screen: ScreenDriver): String =
        screen.string(R.string.insights_chart_label_heatmap_past_weeks, ChartDefaults.HEATMAP_WEEK_COUNT)

    /**
     * 確認幾段文字由上而下的順序
     *
     * @param texts 預期的順序
     */
    private fun assertOrder(vararg texts: String) {
        assertEquals(texts.toList(), texts.sortedBy { composeRule.topOf(it) }, "卡片的順序不對")
    }

    /** 測試使用的期間 */
    private companion object {

        /** 三個期間的選項與走勢的標題 */
        val ranges = listOf(
            R.string.insights_chart_label_thirty_days to R.string.insights_chart_label_thirty_day_net_profit,
            R.string.insights_chart_label_six_months to R.string.insights_chart_label_six_month_net_profit,
            R.string.dashboard_overview_label_twelve_months to R.string.insights_chart_label_twelve_month_net_profit,
        )
    }
}
