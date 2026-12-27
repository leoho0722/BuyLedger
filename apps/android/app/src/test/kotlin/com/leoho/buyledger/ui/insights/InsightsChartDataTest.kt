package com.leoho.buyledger.ui.insights

import com.leoho.buyledger.shared.presentation.insights.InsightsCostKind
import com.leoho.buyledger.shared.presentation.insights.InsightsHeatmapCell
import com.leoho.buyledger.shared.presentation.insights.InsightsOrderHeatmap
import com.leoho.buyledger.shared.presentation.insights.InsightsTrendItem
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.chart.BarChartValue
import com.leoho.buyledger.ui.designsystem.chart.HeatmapValue
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試分析的統計轉成圖表的資料與顏色 */
class InsightsChartDataTest {

    /** 驗證長條的順序與標籤不變、朗讀的是有幣別的金額，讀不懂的金額不畫成 0 */
    @Test
    fun trendBars_含有負值與讀不懂的金額_只略過讀不懂的() {
        // Given
        val trend = listOf(
            InsightsTrendItem("26/02", "12520.4"),
            InsightsTrendItem("26/03", "abc"),
            InsightsTrendItem("26/04", "-1200"),
        )

        // When
        val bars = trendBars(trend, Locale.TAIWAN)

        // Then
        val expected = listOf(
            BarChartValue("26/02", 12_520.4, "$12,520"),
            BarChartValue("26/04", -1_200.0, "-$1,200"),
        )
        assertEquals(expected, bars)
    }

    /** 驗證每一格的週次、星期與筆數各自對應，順序不變 */
    @Test
    fun heatmapValues_週次與星期不同的格子_各欄位對應而且順序不變() {
        // Given
        val cells = listOf(
            InsightsHeatmapCell(week = 7, weekday = 2, orderCount = 5),
            InsightsHeatmapCell(week = 0, weekday = 6, orderCount = 1),
        )

        // When
        val values = heatmapValues(InsightsOrderHeatmap(cells, maxCount = 5))

        // Then
        val expected = listOf(
            HeatmapValue(week = 7, weekday = 2, count = 5),
            HeatmapValue(week = 0, weekday = 6, count = 1),
        )
        assertEquals(expected, values)
    }

    /** 驗證固定項目的顏色不受其他項目影響，費用依出現的順序輪流使用三種顏色 */
    @Test
    fun insightsCostColors_四種費用_第四種回到第一種顏色() {
        // Given
        val palette = LedgerPalette.light
        val fees = listOf("刷卡手續費", "平台手續費", "金流手續費", "包材費").map { InsightsCostKind.Fee(it) }
        val kinds = listOf(InsightsCostKind.ItemCost, InsightsCostKind.InternationalShipping) + fees

        // When
        val colors = insightsCostColors(kinds, palette)

        // Then
        val expected = listOf(
            palette.accent,
            palette.purple,
            palette.orange,
            palette.pink,
            palette.yellow,
            palette.orange,
        )
        assertEquals(expected, colors)
    }
}
