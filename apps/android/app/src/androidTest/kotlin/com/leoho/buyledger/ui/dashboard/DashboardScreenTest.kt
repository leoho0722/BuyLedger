package com.leoho.buyledger.ui.dashboard

import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.dashboard.DashboardContent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardGoal
import com.leoho.buyledger.shared.presentation.dashboard.DashboardMonth
import com.leoho.buyledger.testing.contentWithoutScreenReaderStop
import com.leoho.buyledger.testing.screenReaderStops
import com.leoho.buyledger.ui.designsystem.ComponentRule
import com.leoho.buyledger.ui.format.MonthOverMonthStyle
import com.leoho.buyledger.ui.format.formatMonthOverMonth
import com.leoho.buyledger.ui.format.formatPercent
import com.leoho.buyledger.ui.format.formatTwd
import org.junit.Rule
import java.time.ZoneOffset
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試總覽各種內容交給 TalkBack 的元素：引導的插圖、KPI 卡與讀取中的佔位 */
class DashboardScreenTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示總覽的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    // spectra-scenario: assistive-announcement-hygiene / Onboarding illustration is not announced
    /** 驗證還沒有訂單時只朗讀標題、歡迎詞、說明與按鈕，插圖與按鈕的圖示沒有說明 */
    @Test
    fun onboarding_沒有訂單_插圖不朗讀() {
        // Given／When
        val screen = component.show { DashboardScreen(DashboardContent.Onboarding, ZoneOffset.UTC, onIntent = {}) }
        screen.waitForText(R.string.dashboard_overview_label_welcome_buyledger)

        // Then
        assertEquals(emptyList(), composeRule.spokenDescriptions())
        assertEquals(
            listOf(
                screen.string(R.string.dashboard_overview_title_overview),
                screen.string(R.string.dashboard_overview_label_welcome_buyledger),
                screen.string(R.string.dashboard_overview_message_there_orders_yet),
                screen.string(R.string.dashboard_overview_label_create_first_order),
            ),
            screen.texts,
        )
    }

    // spectra-scenario: assistive-element-grouping / Key metric tile is one traversal stop
    // spectra-scenario: assistive-element-grouping / Decorative dot is skipped
    /** 驗證每張 KPI 卡朗讀成一個元素，名稱、數值與和上月的比較都在裡面，圓點沒有說明 */
    @Test
    fun kpi_四張卡片_各自朗讀成一個元素() {
        // Given
        val month = makeMonth(profit = "12520")

        // When
        val screen = component.show { DashboardKpiGrid(month, activeOrderCount = 5) }
        val tiles = composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.Text))
            .fetchSemanticsNodes()
            .sortedWith(compareBy<SemanticsNode>({ it.positionInRoot.y }, { it.positionInRoot.x }))
            .map { node ->
                node.config[SemanticsProperties.Text].map { it.text } to
                    node.config.getOrNull(SemanticsProperties.StateDescription)
            }

        // Then
        val locale = screen.locale
        assertEquals(
            listOf<Pair<List<String>, String?>>(
                listOf(
                    screen.string(R.string.dashboard_overview_label_revenue),
                    formatMonthOverMonth("0.182", MonthOverMonthStyle.SIGNED_PERCENT),
                ) to formatTwd("53780", locale),
                listOf(
                    screen.string(R.string.orders_detail_label_cost),
                    formatMonthOverMonth("-0.054", MonthOverMonthStyle.SIGNED_PERCENT),
                ) to formatTwd("41260", locale),
                listOf(
                    screen.string(R.string.orders_detail_label_gross_margin),
                    formatMonthOverMonth("0.012", MonthOverMonthStyle.SIGNED_POINTS),
                ) to formatPercent("0.2328", 1..1),
                listOf(
                    screen.string(R.string.dashboard_overview_label_active_orders),
                    screen.string(R.string.dashboard_overview_label_active_count_in_progress, "5"),
                ) to "5",
            ),
            tiles,
        )
        assertEquals(emptyList(), composeRule.spokenDescriptions())
    }

    // spectra-scenario: chart-accessibility / A chart on a platform without a native chart description
    /** 驗證走勢圖先朗讀趨勢，再依序朗讀每個月是第幾筆與金額，而且每一項都是 TalkBack 的停留點 */
    @Test
    fun hero_三個月的走勢_先讀趨勢再依序讀每個月的金額() {
        // Given
        val month = makeMonth(profit = "12520")
        val goal = DashboardGoal(amount = "80000", progress = 0.15, percent = 15)

        // When
        val screen = component.show { DashboardHeroCard(month, profitTrend = listOf(8000.0, -1500.0, 12520.0), goal) }

        // Then
        val locale = screen.locale
        val points = listOf("1" to "8000", "2" to "-1500", "3" to "12520").map { (number, amount) ->
            screen.string(R.string.common_general_label_point_ld, number) to formatTwd(amount, locale)
        }
        val trend = screen.string(
            R.string.dashboard_overview_accessibility_trend_up,
            3,
            formatTwd("-1500", locale),
            formatTwd("12520", locale),
        )
        assertEquals(
            listOf<Pair<String, String?>>(trend to null) + points,
            composeRule
                .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.ContentDescription))
                .fetchSemanticsNodes()
                .map { node ->
                    node.config[SemanticsProperties.ContentDescription].single() to
                        node.config.getOrNull(SemanticsProperties.StateDescription)
                },
        )
        val names = listOf(trend) + points.map { it.first }
        assertEquals(names, screenReaderStops().filter { it in names })
        assertEquals(emptyList(), contentWithoutScreenReaderStop())
    }

    /** 驗證讀取中只朗讀「載入中」，除了標題沒有任何文字或數值 */
    @Test
    fun loading_讀取中_不顯示任何數值() {
        // Given／When
        val screen = component.show { DashboardScreen(DashboardContent.Loading, ZoneOffset.UTC, onIntent = {}) }
        val loading = screen.string(R.string.common_action_label_loading)
        screen.waitForDescription(loading)

        // Then
        assertEquals(listOf(screen.string(R.string.dashboard_overview_title_overview)), screen.texts)
        assertEquals(listOf(loading), composeRule.spokenDescriptions())
        composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.StateDescription))
            .assertCountEquals(0)
    }

    /**
     * 建立本月的摘要；營業額是 53780、成本是 41260，毛利率 23.28%
     *
     * @param profit 淨獲利的正規化十進位字串
     * @return 有上月可以比較的摘要
     */
    private fun makeMonth(profit: String) = DashboardMonth(
        revenue = "53780",
        cost = "41260",
        profit = profit,
        margin = "0.2328",
        orderCount = 8,
        revenueChange = "0.182",
        costChange = "-0.054",
        profitChange = "0.246",
        marginChange = "0.012",
    )
}
