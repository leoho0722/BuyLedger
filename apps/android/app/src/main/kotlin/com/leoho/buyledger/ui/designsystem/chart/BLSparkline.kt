package com.leoho.buyledger.ui.designsystem.chart

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Dp
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.format.formatCount
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 折線圖的一個資料點
 *
 * @property value 決定高度的數值
 * @property valueDescription 朗讀的數值，例如「NT$142」
 */
@Immutable
data class SparklineValue(val value: Double, val valueDescription: String)

/**
 * 只顯示趨勢的小型折線圖；先朗讀趨勢，再逐點朗讀數值
 *
 * @param data 由舊到新的資料點；少於兩個時不畫線，也沒有可以逐點朗讀的內容
 * @param summary 朗讀的趨勢；`null` 時對輔助技術隱藏，旁邊要有相同內容的文字
 * @param modifier 套用在整張圖的 modifier
 * @param color 線的顏色，線下填同色的淡色
 * @param height 標準字級時的高度，隨字級放大
 */
@Composable
fun BLSparkline(
    data: List<SparklineValue>,
    summary: String?,
    modifier: Modifier = Modifier,
    color: Color = LedgerPalette.current.green,
    height: Dp = ChartDefaults.sparklineHeight,
) {
    val description = if (summary == null) Modifier else Modifier.chartSummary(summary)
    Box(modifier.fillMaxWidth().height(height.scaledWithFont()).then(description)) {
        SparklinePlot(data.map { it.value }, color)
        if (summary != null && data.size > 1) {
            Row(Modifier.fillMaxSize()) {
                data.forEachIndexed { index, value -> SparklineValueArea(index + 1, value, Modifier.weight(1f)) }
            }
        }
    }
}

/**
 * 折線與線下的填色
 *
 * @param values 由舊到新的數值
 * @param color 線的顏色
 */
@Composable
private fun SparklinePlot(values: List<Double>, color: Color) {
    Spacer(
        Modifier
            .fillMaxSize()
            .drawWithCache {
                val points = sparklinePoints(values, size.width, size.height, ChartDefaults.sparklineInset.toPx())
                val line = Path()
                val area = Path()
                points.forEachIndexed { index, point ->
                    if (index == 0) {
                        line.moveTo(point.x, point.y)
                        area.moveTo(point.x, size.height)
                    } else {
                        line.lineTo(point.x, point.y)
                    }
                    area.lineTo(point.x, point.y)
                }
                points.lastOrNull()?.let { area.lineTo(it.x, size.height) }
                val stroke = Stroke(
                    width = ChartDefaults.sparklineStrokeWidth.toPx(),
                    cap = StrokeCap.Round,
                    join = StrokeJoin.Round,
                )

                onDrawBehind {
                    drawPath(area, color, alpha = ChartDefaults.SPARKLINE_FILL_ALPHA)
                    drawPath(line, color, style = stroke)
                }
            },
    )
}

/**
 * 疊在折線上的透明區塊，朗讀一個資料點
 *
 * @param number 由左邊數來第幾個，從 1 開始
 * @param value 資料點
 * @param modifier 決定寬度的 modifier
 */
@Composable
private fun SparklineValueArea(
    number: Int,
    value: SparklineValue,
    modifier: Modifier,
) {
    val label = stringResource(R.string.common_general_label_point_ld, formatCount(number))
    Spacer(modifier.fillMaxHeight().chartDatum(label, value.valueDescription))
}

/** 有起伏的趨勢的預覽 */
@PreviewLightDark
@Composable
private fun BLSparklinePreview() {
    LKTheme {
        BLSparkline(
            data = listOf(12, 18, 15, 26, 22, 31).map { SparklineValue(it.toDouble(), "NT$$it") },
            summary = null,
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
        )
    }
}
