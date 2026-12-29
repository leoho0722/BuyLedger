package com.leoho.buyledger.ui.designsystem.chart

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** 圖表的尺寸與對比；LeoKit 沒有對應的 token，數值和 iOS 相同，也只寫在這個檔案 */
object ChartDefaults {

    /** 長條圖的高度，包含 X 軸標籤 */
    val barChartHeight: Dp = 180.dp

    /** 分析頁走勢長條圖的高度，包含 X 軸標籤 */
    val trendBarChartHeight: Dp = 200.dp

    /** 可以捲動時每一筆資料至少佔用的寬度 */
    val minBarWidth: Dp = 44.dp

    /** X 軸標籤的最小間距 */
    val minLabelSpacing: Dp = 28.dp

    /** 長條占一筆資料寬度的比例，其餘是長條之間的空白 */
    const val BAR_WIDTH_RATIO: Float = 0.7f

    /** 圈狀圖的直徑 */
    val donutDiameter: Dp = 150.dp

    /** 圈狀圖中央空白的直徑占整個圓環的比例 */
    const val DONUT_INNER_RATIO: Float = 0.68f

    /** 圈狀圖每一段的兩側往內縮的距離，相鄰兩段之間的空隙是它的兩倍 */
    val donutSegmentInset: Dp = 1.dp

    /** 走勢圖的高度 */
    val sparklineHeight: Dp = 40.dp

    /** 總覽主卡片走勢圖的高度 */
    val heroSparklineHeight: Dp = 36.dp

    /** 走勢圖的線寬 */
    val sparklineStrokeWidth: Dp = 1.6.dp

    /** 走勢圖的線和上下邊緣的距離，最高與最低的點才不會被裁掉 */
    val sparklineInset: Dp = 2.dp

    /** 走勢圖線下填色的不透明度 */
    const val SPARKLINE_FILL_ALPHA: Float = 0.16f

    /** 熱度圖涵蓋的週數，由最早的一週排到本週 */
    const val HEATMAP_WEEK_COUNT: Int = 8

    /** 熱度圖星期欄的寬度 */
    val heatmapWeekdayWidth: Dp = 28.dp

    /** 熱度圖一格的高度；可以捲動時也是一格的寬度 */
    val heatmapCellHeight: Dp = 30.dp

    /** 長條頂端混入白色的比例 */
    private const val BAR_HIGHLIGHT_RATIO = 0.2f

    /** 一般大小的文字和背景至少要有的對比 (WCAG AA) */
    private const val MIN_TEXT_CONTRAST = 4.5f

    /** 計算對比時兩個顏色的亮度都要加上的數值 (WCAG) */
    private const val CONTRAST_OFFSET = 0.05f

    /**
     * 建立一條長條的漸層，頂端較淺
     *
     * @param color 長條的顏色
     * @param top 長條的上緣
     * @param bottom 長條的下緣
     * @return 由 [top] 到 [bottom] 的漸層
     */
    internal fun barBrush(
        color: Color,
        top: Float,
        bottom: Float,
    ): Brush = Brush.verticalGradient(
        colors = listOf(lerp(color, Color.White, BAR_HIGHLIGHT_RATIO), color),
        startY = top,
        endY = bottom,
    )

    /**
     * 選擇熱度圖格子裡數字的顏色
     *
     * @param background 格子的顏色
     * @return 白色的對比足夠時使用白色，否則使用黑色
     */
    internal fun heatmapNumeralColor(background: Color): Color {
        val whiteContrast = (1 + CONTRAST_OFFSET) / (background.luminance() + CONTRAST_OFFSET)
        return if (whiteContrast >= MIN_TEXT_CONTRAST) Color.White else Color.Black
    }
}

/**
 * 隨系統字級縮放的尺寸，圖表和旁邊的文字才會維持相同的比例
 *
 * @receiver 標準字級時的尺寸
 * @return 目前字級的尺寸
 */
@Composable
@ReadOnlyComposable
internal fun Dp.scaledWithFont(): Dp = this * LocalDensity.current.fontScale
