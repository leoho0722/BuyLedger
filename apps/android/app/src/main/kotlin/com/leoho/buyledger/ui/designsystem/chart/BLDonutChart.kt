package com.leoho.buyledger.ui.designsystem.chart

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.center
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 畫圓弧時十二點鐘方向的角度 */
private const val TWELVE_O_CLOCK = -90f

/** 一整圈的角度 */
private const val FULL_CIRCLE = 360f

/**
 * 圈狀圖的一段
 *
 * @property id 這一段的識別碼；兩段的名稱相同時仍是兩段
 * @property label 朗讀的名稱
 * @property value 決定占比的數值，負值不畫
 * @property color 這一段的顏色，和呼叫端的圖例相同
 * @property valueDescription 朗讀的數值，例如「NT$420」
 */
@Immutable
data class DonutSegment(
    val id: String,
    val label: String,
    val value: Double,
    val color: Color,
    val valueDescription: String,
)

/**
 * 中央有標題與數值的圈狀圖；每一段可以個別朗讀，整張圖的摘要指出占比最高的一段
 *
 * 顏色不是唯一的區別，呼叫端要另外顯示有名稱的圖例。字級 1.5 倍以上時文字移到圖的下方
 *
 * @param centerTitle 中央數值的標題
 * @param centerValue 中央的數值，維持一行，放不下時縮小
 * @param segments 由十二點鐘方向順時針排列的區段；沒有資料時摘要說明沒有資料
 * @param modifier 套用在整個元件的 modifier
 */
@Composable
fun BLDonutChart(
    centerTitle: String,
    centerValue: String,
    segments: List<DonutSegment>,
    modifier: Modifier = Modifier,
) {
    val ringModifier = Modifier
        .widthIn(max = ChartDefaults.donutDiameter.scaledWithFont())
        .fillMaxWidth()
        .aspectRatio(1f)
    if (usesStackedLayout()) {
        Column(
            modifier,
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            DonutRing(segments, ringModifier)
            DonutCenter(centerTitle, centerValue, minValueScale = 0.5f)
        }
    } else {
        Box(modifier, contentAlignment = Alignment.Center) {
            Box(ringModifier, contentAlignment = Alignment.Center) {
                DonutRing(segments, Modifier.fillMaxSize())
                DonutCenter(
                    centerTitle,
                    centerValue,
                    minValueScale = 0.6f,
                    // 限制在圓環中央的空白內
                    modifier = Modifier
                        .fillMaxWidth(ChartDefaults.DONUT_INNER_RATIO)
                        .padding(horizontal = LKSpacing.spacing8),
                )
            }
        }
    }
}

/**
 * 圓環；上面疊一欄朗讀用的透明區塊，由上而下和區段的順序相同
 *
 * 朗讀的位置和圓弧不完全重疊：很小的區段依圓弧配置時，會被相鄰的區段蓋住而讀不到
 *
 * @param segments 由十二點鐘方向順時針排列的區段
 * @param modifier 決定直徑的 modifier
 */
@Composable
private fun DonutRing(segments: List<DonutSegment>, modifier: Modifier) {
    Box(modifier.chartSummary(donutChartSummary(segments))) {
        Spacer(
            Modifier
                .fillMaxSize()
                .drawWithCache {
                    val outerRadius = size.minDimension / 2
                    val innerRadius = outerRadius * ChartDefaults.DONUT_INNER_RATIO
                    val inset = ChartDefaults.donutSegmentInset.toPx()
                    val sweeps = donutSweeps(segments.map { it.value })
                    // 只有一段時是完整的圓環，沒有要分開的區段
                    val wholeRing = segments.getOrNull(sweeps.indexOfFirst { it.sweepAngle >= FULL_CIRCLE })
                    val paths = sweeps.map { donutSegmentPath(size.center, innerRadius, outerRadius, it, inset) }

                    onDrawBehind {
                        if (wholeRing != null) {
                            drawCircle(
                                wholeRing.color,
                                radius = (innerRadius + outerRadius) / 2,
                                style = Stroke(outerRadius - innerRadius),
                            )
                        } else {
                            paths.forEachIndexed { index, path -> drawPath(path, segments[index].color) }
                        }
                    }
                },
        )
        Column(Modifier.fillMaxSize()) {
            segments.forEach { segment ->
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .chartDatum(segment.label, segment.valueDescription),
                )
            }
        }
    }
}

/**
 * 建立圓環一段的形狀
 *
 * @param center 圓心
 * @param innerRadius 內圈的半徑
 * @param outerRadius 外圈的半徑
 * @param sweep 這一段的角度
 * @param inset 兩側往內縮的距離
 * @return 封閉的形狀；角度是 0 時沒有內容
 */
private fun donutSegmentPath(
    center: Offset,
    innerRadius: Float,
    outerRadius: Float,
    sweep: DonutSweep,
    inset: Float,
): Path {
    val path = Path()
    if (sweep.sweepAngle <= 0) return path

    val start = TWELVE_O_CLOCK + sweep.startAngle
    val end = start + sweep.sweepAngle
    val outerInset = donutInsetAngle(inset, outerRadius, sweep.sweepAngle)
    val innerInset = donutInsetAngle(inset, innerRadius, sweep.sweepAngle)
    path.arcTo(
        rect = Rect(center, outerRadius),
        startAngleDegrees = start + outerInset,
        sweepAngleDegrees = sweep.sweepAngle - outerInset * 2,
        forceMoveTo = true,
    )
    // 沿著內圈逆時針回到開始的一側
    path.arcTo(
        rect = Rect(center, innerRadius),
        startAngleDegrees = end - innerInset,
        sweepAngleDegrees = innerInset * 2 - sweep.sweepAngle,
        forceMoveTo = false,
    )
    path.close()
    return path
}

/**
 * 圓環中央或下方的標題與數值，合併成一個朗讀的元素
 *
 * @param title 數值的標題
 * @param value 維持一行的數值
 * @param minValueScale 數值放不下時最小的縮放比例
 * @param modifier 限制寬度的 modifier
 */
@Composable
private fun DonutCenter(
    title: String,
    value: String,
    minValueScale: Float,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier.semantics(mergeDescendants = true) {},
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing2),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            title,
            color = LKTheme.colors.textSecondary,
            textAlign = TextAlign.Center,
            style = LKTheme.typography.caption,
        )
        BLAmountText(
            value,
            style = LKTheme.typography.headline,
            color = LKTheme.colors.textPrimary,
            minScale = minValueScale,
        )
    }
}

/**
 * 組成整張圖朗讀的摘要
 *
 * @param segments 全部區段
 * @return 區段的數量與占比最高的一段；沒有資料時說明沒有資料
 */
@Composable
private fun donutChartSummary(segments: List<DonutSegment>): String {
    val largest =
        segments.maxByOrNull { it.value } ?: return stringResource(R.string.common_ui_label_donut_chart_empty)
    return pluralStringResource(
        R.plurals.common_ui_accessibility_donut_chart_summary,
        segments.size,
        segments.size,
        largest.label,
        largest.valueDescription,
    )
}

/** 三段的預覽，標準字級的文字在中央，大字級在下方 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLDonutChartPreview() {
    LKTheme {
        BLDonutChart(
            centerTitle = "總支出",
            centerValue = "NT$1,020",
            segments = listOf(
                DonutSegment("food", "餐飲", 420.0, LedgerPalette.current.accent, valueDescription = "NT$420"),
                DonutSegment("traffic", "交通", 240.0, LedgerPalette.current.green, valueDescription = "NT$240"),
                DonutSegment("shopping", "購物", 360.0, LedgerPalette.current.orange, valueDescription = "NT$360"),
            ),
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
        )
    }
}
