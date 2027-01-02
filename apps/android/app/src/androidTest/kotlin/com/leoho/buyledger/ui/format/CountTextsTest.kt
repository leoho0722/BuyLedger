package com.leoho.buyledger.ui.format

import androidx.annotation.PluralsRes
import androidx.compose.foundation.layout.Column
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.presentation.customers.CustomerItem
import com.leoho.buyledger.shared.presentation.dashboard.DashboardMonth
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.customers.CustomerRow
import com.leoho.buyledger.ui.dashboard.DashboardHeroCard
import com.leoho.buyledger.ui.dashboard.DashboardKpiGrid
import com.leoho.buyledger.ui.dashboard.valueOf
import com.leoho.buyledger.ui.designsystem.ComponentRule
import com.leoho.buyledger.ui.designsystem.chart.BLHeatmap
import com.leoho.buyledger.ui.designsystem.chart.ChartDefaults
import com.leoho.buyledger.ui.designsystem.chart.HeatmapValue
import org.junit.Rule
import java.time.ZoneOffset
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試超過一千的筆數：文字裡的筆數有千分位，總覽進行中訂單的筆數沒有，兩者都和 iOS 相同 */
class CountTextsTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示元件的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證客戶列的訂單筆數有千分位 */
    @Test
    fun customerRow_筆數超過一千_有千分位() {
        // Given
        val customer = CustomerItem("王小明", CustomerTier.VIP, COUNT, totalSpent = "1000", lastOrderEpochMillis = 0)

        // When
        val screen = component.show { CustomerRow(customer, ZoneOffset.UTC, Locale.TAIWAN) }

        // Then
        screen.waitForText("· " + screen.countText(R.plurals.customers_list_label_order_count))
    }

    /** 驗證總覽的本月筆數有千分位，進行中訂單的數值與說明都沒有 */
    @Test
    fun dashboard_筆數超過一千_本月筆數有千分位而進行中的筆數沒有() {
        // Given
        val month = DashboardMonth(
            revenue = "0",
            cost = "0",
            profit = "0",
            margin = "0",
            orderCount = COUNT,
            revenueChange = null,
            costChange = null,
            profitChange = null,
            marginChange = null,
        )

        // When
        val screen = component.show {
            Column {
                DashboardHeroCard(month, profitTrend = emptyList(), goal = null)
                DashboardKpiGrid(month, activeOrderCount = COUNT)
            }
        }

        // Then
        screen.waitForText(screen.countText(R.plurals.dashboard_overview_label_order_count))
        screen.waitForText(screen.string(R.string.dashboard_overview_label_active_count_in_progress, "$COUNT"))
        val activeOrders = screen.string(R.string.dashboard_overview_label_active_orders)
        assertEquals("$COUNT", composeRule.valueOf(activeOrders))
    }

    /** 驗證熱度圖朗讀的摘要與格子的筆數都有千分位 */
    @Test
    fun heatmap_筆數超過一千_朗讀的筆數有千分位() {
        // Given
        val values = listOf(HeatmapValue(week = 7, weekday = 0, count = COUNT))

        // When
        val screen = component.show { BLHeatmap(values, maxCount = COUNT, weekdayLabels = List(7) { "一" }) }

        // Then
        val summary = screen.activity.resources.getQuantityString(
            R.plurals.insights_chart_accessibility_heatmap_summary,
            COUNT,
            ChartDefaults.HEATMAP_WEEK_COUNT,
            COUNT_TEXT,
        )
        composeRule.onNode(hasContentDescription(summary)).assertExists()
        composeRule
            .onNode(hasStateDescription(screen.countText(R.plurals.insights_chart_accessibility_order_count)))
            .assertExists()
    }

    /**
     * 只有筆數的複數字串
     *
     * @receiver 顯示著元件的畫面
     * @param id 字串資源
     * @return 筆數是 [COUNT_TEXT] 的文字
     */
    private fun ScreenDriver.countText(@PluralsRes id: Int): String =
        activity.resources.getQuantityString(id, COUNT, COUNT_TEXT)

    /** 測試共用的筆數 */
    private companion object {

        /** 需要千分位的筆數 */
        const val COUNT = 1_234

        /** [COUNT] 在畫面上的寫法 */
        const val COUNT_TEXT = "1,234"
    }
}
