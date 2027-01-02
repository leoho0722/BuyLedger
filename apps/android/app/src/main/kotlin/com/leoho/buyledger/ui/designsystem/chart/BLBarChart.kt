package com.leoho.buyledger.ui.designsystem.chart

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Dp
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKRadius
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 長條圖的一筆資料
 *
 * @property label X 軸顯示與朗讀的名稱，例如「4 月」
 * @property value 決定長條高度的數值，負值由 0 往下畫
 * @property valueDescription 朗讀的數值，例如「NT$142」
 */
@Immutable
data class BarChartValue(
    val label: String,
    val value: Double,
    val valueDescription: String,
)

/**
 * 只有 X 軸的長條圖；每一條可以個別朗讀，整張圖的摘要指出最高與最低
 *
 * 字級 1.5 倍以上時不捲動，改為減少 X 軸標籤
 *
 * @param bars 由舊到新的資料；沒有資料時摘要說明沒有資料
 * @param modifier 套用在整張圖的 modifier
 * @param height 標準字級時的高度，包含 X 軸標籤，隨字級放大
 * @param isScrollEnabled 放不下時是否可以左右捲動，一開始停在最新的資料
 */
@Composable
fun BLBarChart(
    bars: List<BarChartValue>,
    modifier: Modifier = Modifier,
    height: Dp = ChartDefaults.barChartHeight,
    isScrollEnabled: Boolean = false,
) {
    val isStacked = usesStackedLayout()
    BoxWithConstraints(
        modifier
            .fillMaxWidth()
            .height(height.scaledWithFont())
            .chartSummary(barChartSummary(bars)),
    ) {
        val visibleCount =
            visibleBarCount(bars.size, maxWidth.value, ChartDefaults.minBarWidth.value, isScrollEnabled)
        if (bars.size > visibleCount && !isStacked) {
            val contentWidth = maxWidth * bars.size / visibleCount
            // 換成另一段期間時回到最新的資料
            key(bars.map { it.label }) {
                Box(Modifier.fillMaxSize().horizontalScroll(rememberScrollState(), reverseScrolling = true)) {
                    BarPlot(bars, isStacked, Modifier.width(contentWidth).fillMaxHeight())
                }
            }
        } else {
            BarPlot(bars, isStacked, Modifier.fillMaxSize())
        }
    }
}

/**
 * 全部長條與 X 軸標籤，上面疊一排朗讀用的透明區塊
 *
 * @param bars 由舊到新的資料
 * @param isStacked 是否使用大字級的標籤間距與對齊
 * @param modifier 決定全部長條寬度與高度的 modifier
 */
@Composable
private fun BarPlot(
    bars: List<BarChartValue>,
    isStacked: Boolean,
    modifier: Modifier,
) {
    val accent = LedgerPalette.current.accent
    val labelStyle = LKTheme.typography.caption.copy(color = LKTheme.colors.textSecondary)
    val labelSpacing =
        if (isStacked) ChartDefaults.minLabelSpacing.scaledWithFont() * 2 else ChartDefaults.minLabelSpacing
    // 量好的標籤由 `remember` 保存，不需要另外的快取
    val textMeasurer = rememberTextMeasurer(cacheSize = 0)
    val labels = remember(bars, labelStyle, textMeasurer) {
        bars.map { textMeasurer.measure(it.label, labelStyle, softWrap = false, maxLines = 1) }
    }

    Box(modifier) {
        Spacer(
            Modifier
                .fillMaxSize()
                .drawWithCache {
                    val labelHeight = labels.maxOfOrNull { it.size.height } ?: 0
                    val plotHeight = maxOf(0f, size.height - labelHeight - LKSpacing.spacing4.toPx())
                    val slotWidth = size.width / maxOf(1, bars.size)
                    val barWidth = slotWidth * ChartDefaults.BAR_WIDTH_RATIO
                    val cornerRadius = CornerRadius(LKRadius.radius4.toPx())
                    val spans = barSpans(bars.map { it.value }, plotHeight)
                    val brushes = spans.map { ChartDefaults.barBrush(accent, it.top, it.bottom) }
                    // 最長的標籤比固定的間距寬時以它為準，標籤才不會重疊
                    val widestLabel = labels.maxOfOrNull { it.size.width } ?: 0
                    val shownLabels = stridedLabelIndices(
                        total = bars.size,
                        chartWidth = size.width,
                        minSpacing = maxOf(labelSpacing.toPx(), widestLabel.toFloat()),
                    )

                    onDrawBehind {
                        spans.forEachIndexed { index, span ->
                            if (span.bottom <= span.top) return@forEachIndexed
                            drawRoundRect(
                                brush = brushes[index],
                                topLeft = Offset(slotWidth * index + (slotWidth - barWidth) / 2, span.top),
                                size = Size(barWidth, span.bottom - span.top),
                                cornerRadius = cornerRadius,
                            )
                        }
                        shownLabels.forEachIndexed { position, index ->
                            val label = labels[index]
                            val start = axisLabelStart(
                                barCenter = slotWidth * (index + 0.5f),
                                labelWidth = label.size.width.toFloat(),
                                chartWidth = size.width,
                                anchor = axisLabelAnchor(position, shownLabels.size, isStacked),
                            )
                            drawText(label, topLeft = Offset(start, size.height - labelHeight))
                        }
                    }
                },
        )
        Row(Modifier.fillMaxSize()) {
            bars.forEach { bar ->
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .chartDatum(bar.label, bar.valueDescription),
                )
            }
        }
    }
}

/**
 * 決定 X 軸標籤對齊長條中心的位置；大字級的標籤較寬，首尾兩個往內側展開
 *
 * @param position 顯示的標籤中的第幾個，由 0 起算
 * @param count 顯示的標籤數量
 * @param isStacked 是否為大字級
 * @return 對齊的位置
 */
private fun axisLabelAnchor(
    position: Int,
    count: Int,
    isStacked: Boolean,
): AxisLabelAnchor = when {
    !isStacked || count <= 1 -> AxisLabelAnchor.CENTER
    position == 0 -> AxisLabelAnchor.START
    position == count - 1 -> AxisLabelAnchor.END
    else -> AxisLabelAnchor.CENTER
}

/**
 * 組成整張圖朗讀的摘要
 *
 * @param bars 由舊到新的資料
 * @return 期數以及最高與最低的一筆；沒有資料時說明沒有資料
 */
@Composable
private fun barChartSummary(bars: List<BarChartValue>): String {
    val highest = bars.maxByOrNull { it.value } ?: return stringResource(R.string.common_ui_label_bar_chart_empty)
    val lowest = bars.minBy { it.value }
    return pluralStringResource(
        R.plurals.common_ui_accessibility_bar_chart_summary,
        bars.size,
        bars.size,
        highest.label,
        highest.valueDescription,
        lowest.label,
        lowest.valueDescription,
    )
}

/** 四個月的預覽，其中一個月是負值 */
@PreviewLightDark
@Composable
private fun BLBarChartPreview() {
    LKTheme {
        BLBarChart(
            bars = listOf(
                BarChartValue("1 月", value = 82.0, valueDescription = "NT$82"),
                BarChartValue("2 月", value = 126.0, valueDescription = "NT$126"),
                BarChartValue("3 月", value = -36.0, valueDescription = "-NT$36"),
                BarChartValue("4 月", value = 142.0, valueDescription = "NT$142"),
            ),
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
        )
    }
}

/** 30 天的預覽，標準字級可以捲動，大字級減少標籤 */
@Preview
@Preview(fontScale = 2f)
@Composable
private fun BLBarChartScrollingPreview() {
    LKTheme {
        BLBarChart(
            bars = (1..30).map { day ->
                val profit = day * 37 % 160 + 20
                BarChartValue("4/$day", value = profit.toDouble(), valueDescription = "NT$$profit")
            },
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            height = ChartDefaults.trendBarChartHeight,
            isScrollEnabled = true,
        )
    }
}
