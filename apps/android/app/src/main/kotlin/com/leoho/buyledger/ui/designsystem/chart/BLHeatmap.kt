package com.leoho.buyledger.ui.designsystem.chart

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.formatCount
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 熱度圖有筆數的一格
 *
 * @property week 第幾週，0 是最早的一週
 * @property weekday 星期幾，0 是週一
 * @property count 這一天的筆數，大於 0
 */
@Immutable
data class HeatmapValue(
    val week: Int,
    val weekday: Int,
    val count: Int,
)

/**
 * 以深淺顯示每天筆數的熱度圖，每欄是一週，每列是星期幾
 *
 * 有筆數的格子可以個別朗讀，沒有的不朗讀。字級 1.5 倍以上時星期固定在左側，各週可以左右捲動
 *
 * @param values 最近 [ChartDefaults.HEATMAP_WEEK_COUNT] 週有筆數的日子；沒有列出的格子是 0 筆
 * @param maxCount 單日最高的筆數；[values] 是空的時不使用
 * @param weekdayLabels 由週一到週日的七個星期縮寫
 * @param modifier 套用在整張圖的 modifier
 */
@Composable
fun BLHeatmap(
    values: List<HeatmapValue>,
    maxCount: Int,
    weekdayLabels: List<String>,
    modifier: Modifier = Modifier,
) {
    val summary = if (values.isEmpty()) {
        stringResource(R.string.insights_chart_accessibility_heatmap_empty, ChartDefaults.HEATMAP_WEEK_COUNT)
    } else {
        pluralStringResource(
            R.plurals.insights_chart_accessibility_heatmap_summary,
            maxCount,
            ChartDefaults.HEATMAP_WEEK_COUNT,
            formatCount(maxCount),
        )
    }
    val gridModifier = modifier.chartSummary(summary)
    val counts = values.associate { (it.week to it.weekday) to it.count }
    if (usesStackedLayout()) {
        ScrollableHeatmap(counts, maxCount, weekdayLabels, gridModifier)
    } else {
        FittedHeatmap(counts, maxCount, weekdayLabels, gridModifier)
    }
}

/**
 * 各週平分可用寬度的熱度圖
 *
 * @param counts 有訂單的格子的筆數，以第幾週與星期幾查找
 * @param maxCount 單日最高的筆數
 * @param weekdayLabels 由週一到週日的星期縮寫
 * @param modifier 套用在整張圖的 modifier
 */
@Composable
private fun FittedHeatmap(
    counts: Map<Pair<Int, Int>, Int>,
    maxCount: Int,
    weekdayLabels: List<String>,
    modifier: Modifier,
) {
    val weekdayWidth = ChartDefaults.heatmapWeekdayWidth.scaledWithFont()
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
        HeatmapRow {
            Spacer(Modifier.width(weekdayWidth))
            WeekLabels(Modifier.weight(1f))
        }
        weekdayLabels.forEachIndexed { weekday, label ->
            HeatmapRow {
                AxisLabel(label, Modifier.width(weekdayWidth))
                WeekdayCells(counts, maxCount, weekday, label, Modifier.weight(1f))
            }
        }
    }
}

/**
 * 星期固定在左側、各週可以左右捲動的熱度圖，一開始停在本週
 *
 * @param counts 有訂單的格子的筆數，以第幾週與星期幾查找
 * @param maxCount 單日最高的筆數
 * @param weekdayLabels 由週一到週日的星期縮寫
 * @param modifier 套用在整張圖的 modifier
 */
@Composable
private fun ScrollableHeatmap(
    counts: Map<Pair<Int, Int>, Int>,
    maxCount: Int,
    weekdayLabels: List<String>,
    modifier: Modifier,
) {
    val cellSize = ChartDefaults.heatmapCellHeight.scaledWithFont()
    // 兩欄的第一列要一樣高，星期才會對齊右側的格子
    val headerHeight = with(LocalDensity.current) {
        LKTheme.typography.caption.lineHeight
            .toDp()
    }
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            Spacer(Modifier.height(headerHeight))
            weekdayLabels.forEach { label ->
                Box(Modifier.height(cellSize), contentAlignment = Alignment.CenterStart) { AxisLabel(label) }
            }
        }
        Column(
            Modifier.horizontalScroll(rememberScrollState(), reverseScrolling = true),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        ) {
            HeatmapRow(Modifier.height(headerHeight)) { WeekLabels(Modifier.width(cellSize)) }
            weekdayLabels.forEachIndexed { weekday, label ->
                HeatmapRow { WeekdayCells(counts, maxCount, weekday, label, Modifier.width(cellSize)) }
            }
        }
    }
}

/**
 * 熱度圖的一列
 *
 * @param modifier 套用在整列的 modifier
 * @param content 標籤或格子
 */
@Composable
private fun HeatmapRow(modifier: Modifier = Modifier, content: @Composable RowScope.() -> Unit) {
    Row(
        modifier,
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}

/**
 * 每一週的標籤，W1 是最早的一週
 *
 * @param modifier 決定一欄寬度的 modifier
 */
@Composable
private fun WeekLabels(modifier: Modifier) {
    repeat(ChartDefaults.HEATMAP_WEEK_COUNT) { week ->
        Box(modifier, contentAlignment = Alignment.Center) { AxisLabel("W${week + 1}") }
    }
}

/**
 * 週次或星期的標籤；每一格會朗讀自己的星期與週次，所以標籤不朗讀
 *
 * @param text 標籤的文字
 * @param modifier 決定寬度的 modifier
 */
@Composable
private fun AxisLabel(text: String, modifier: Modifier = Modifier) {
    Box(modifier.clearAndSetSemantics {}) {
        Text(
            text,
            color = LKTheme.colors.textSecondary,
            softWrap = false,
            maxLines = 1,
            style = LKTheme.typography.caption,
        )
    }
}

/**
 * 同一個星期幾的全部格子，由最早的一週排到本週
 *
 * @param counts 有訂單的格子的筆數，以第幾週與星期幾查找
 * @param maxCount 單日最高的筆數
 * @param weekday 星期幾，0 是週一
 * @param weekdayLabel 朗讀的星期縮寫
 * @param modifier 決定一格寬度的 modifier
 */
@Composable
private fun WeekdayCells(
    counts: Map<Pair<Int, Int>, Int>,
    maxCount: Int,
    weekday: Int,
    weekdayLabel: String,
    modifier: Modifier,
) {
    repeat(ChartDefaults.HEATMAP_WEEK_COUNT) { week ->
        HeatmapCell(counts[week to weekday] ?: 0, maxCount, weekdayLabel, week + 1, modifier)
    }
}

/**
 * 熱度圖的一格；沒有訂單時沒有數字，也不朗讀
 *
 * @param count 這一天的筆數
 * @param maxCount 單日最高的筆數
 * @param weekdayLabel 朗讀的星期縮寫
 * @param weekNumber 朗讀的第幾週，由 1 起算
 * @param modifier 決定寬度的 modifier
 */
@Composable
private fun HeatmapCell(
    count: Int,
    maxCount: Int,
    weekdayLabel: String,
    weekNumber: Int,
    modifier: Modifier,
) {
    val color = heatmapDepth(count, maxCount)?.let { LedgerPalette.current.heatmap[it] }
    val shapedModifier = modifier
        .height(ChartDefaults.heatmapCellHeight.scaledWithFont())
        .background(color ?: LKTheme.colors.bgSubtle, LKShapes.xs)
    if (color == null) {
        Spacer(shapedModifier)
        return
    }

    val position = stringResource(R.string.insights_chart_accessibility_weekday_week, weekdayLabel, weekNumber)
    val countText =
        pluralStringResource(R.plurals.insights_chart_accessibility_order_count, count, formatCount(count))
    Box(shapedModifier.chartDatum(position, countText), contentAlignment = Alignment.Center) {
        Text(
            count.toString(),
            color = ChartDefaults.heatmapNumeralColor(color),
            softWrap = false,
            maxLines = 1,
            style = LKTheme.typography.labelSm,
        )
    }
}

/** 最近幾週有訂單的預覽，標準字級平分寬度，大字級可以捲動 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLHeatmapPreview() {
    LKTheme {
        BLHeatmap(
            values = listOf(
                HeatmapValue(week = 4, weekday = 5, count = 5),
                HeatmapValue(week = 5, weekday = 1, count = 4),
                HeatmapValue(week = 6, weekday = 4, count = 2),
                HeatmapValue(week = 7, weekday = 0, count = 3),
                HeatmapValue(week = 7, weekday = 2, count = 1),
            ),
            maxCount = 5,
            weekdayLabels = listOf("一", "二", "三", "四", "五", "六", "日"),
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
        )
    }
}
