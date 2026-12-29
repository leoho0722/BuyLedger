package com.leoho.buyledger.ui.designsystem.chart

import kotlin.math.asin
import kotlin.math.ceil
import kotlin.math.roundToInt

/** 一整圈的角度 */
private const val FULL_CIRCLE = 360.0

/** 熱度圖最深的一級，第一級是 0 */
private const val DEEPEST_HEATMAP_LEVEL = 4

/**
 * 計算一個畫面寬度要放幾條長條
 *
 * @param total 資料的筆數
 * @param viewportWidth 可用的寬度
 * @param minBarWidth 可以捲動時每一筆資料至少佔用的寬度，單位和 [viewportWidth] 相同
 * @param isScrollEnabled 放不下時是否可以捲動
 * @return 1 到 [total] 之間的數量；不可以捲動或還沒有寬度時是全部
 */
internal fun visibleBarCount(
    total: Int,
    viewportWidth: Float,
    minBarWidth: Float,
    isScrollEnabled: Boolean,
): Int {
    if (!isScrollEnabled || total <= 0 || viewportWidth <= 0) return maxOf(total, 1)
    return minOf(total, maxOf(1, (viewportWidth / minBarWidth).toInt()))
}

/**
 * 選出要顯示的 X 軸標籤，相鄰標籤至少保留 [minSpacing]，最後一筆一定顯示
 *
 * @param total 資料的筆數
 * @param chartWidth 全部長條的寬度
 * @param minSpacing 標籤的最小間距，單位和 [chartWidth] 相同，要大於 0
 * @return 由小到大的索引；放不下兩個標籤時只有第一筆與最後一筆，沒有資料時是空清單
 */
internal fun stridedLabelIndices(
    total: Int,
    chartWidth: Float,
    minSpacing: Float,
): List<Int> {
    if (total <= 0) return emptyList()

    val capacity = maxOf(1, (chartWidth / minSpacing).toInt())
    if (capacity < 2 && total > 1) return listOf(0, total - 1)

    val stride = maxOf(1, ceil(total.toDouble() / capacity).toInt())
    val indices = (0 until total step stride).toMutableList()
    val distanceToEnd = total - 1 - indices.last()
    when {
        distanceToEnd == 0 -> Unit

        // 加上最後一筆會太擠，改成取代前一個
        distanceToEnd < stride -> indices[indices.lastIndex] = total - 1

        else -> indices += total - 1
    }
    return indices
}

/** X 軸標籤對齊長條中心的位置 */
internal enum class AxisLabelAnchor {

    /** 標籤的開頭對齊長條的中心 */
    START,

    /** 標籤置中 */
    CENTER,

    /** 標籤的結尾對齊長條的中心 */
    END,
}

/**
 * 計算 X 軸標籤開始的位置，不會超出圖表的左右邊緣
 *
 * @param barCenter 長條中心的位置
 * @param labelWidth 標籤的寬度
 * @param chartWidth 全部長條的寬度
 * @param anchor 標籤對齊長條中心的位置
 * @return 標籤左側的位置；標籤比圖表寬時是 0
 */
internal fun axisLabelStart(
    barCenter: Float,
    labelWidth: Float,
    chartWidth: Float,
    anchor: AxisLabelAnchor,
): Float {
    val start = when (anchor) {
        AxisLabelAnchor.START -> barCenter
        AxisLabelAnchor.CENTER -> barCenter - labelWidth / 2
        AxisLabelAnchor.END -> barCenter - labelWidth
    }
    return start.coerceIn(0f, maxOf(0f, chartWidth - labelWidth))
}

/**
 * 一條長條的上下範圍，由上往下遞增
 *
 * @property top 上緣
 * @property bottom 下緣；和 [top] 相同時沒有長條
 */
internal data class BarSpan(val top: Float, val bottom: Float)

/**
 * 把數值換成長條的上下範圍；0 一定在範圍內，正值由 0 往上，負值由 0 往下
 *
 * @param values 依顯示順序的數值
 * @param height 可以畫長條的高度
 * @return 和 [values] 順序相同的範圍；全部是 0 時都在最下方而且沒有高度
 */
internal fun barSpans(values: List<Double>, height: Float): List<BarSpan> {
    // 先除以 2，最高與最低相減才不會超出 `Double` 的範圍
    val highest = maxOf(0.0, values.maxOrNull() ?: 0.0) / 2
    val lowest = minOf(0.0, values.minOrNull() ?: 0.0) / 2
    val range = highest - lowest
    if (range <= 0) return values.map { BarSpan(height, height) }

    val baseline = (highest / range * height).toFloat()
    return values.map { value ->
        val end = ((highest - value / 2) / range * height).toFloat()
        BarSpan(top = minOf(end, baseline), bottom = maxOf(end, baseline))
    }
}

/**
 * 走勢圖上的一點
 *
 * @property x 由左側開始的位置
 * @property y 由上方開始的位置
 */
internal data class SparklinePoint(val x: Float, val y: Float)

/**
 * 把數值換成走勢圖上的點，平均分布在整個寬度
 *
 * 最高與最低相差不到 1 時以 1 計算，很小的變化才不會畫成大幅起伏
 *
 * @param values 依時間順序的數值
 * @param width 圖的寬度
 * @param height 圖的高度
 * @param inset 線和上下邊緣的距離
 * @return 和 [values] 順序相同的點；少於兩個數值時畫不出線，是空清單
 */
internal fun sparklinePoints(
    values: List<Double>,
    width: Float,
    height: Float,
    inset: Float,
): List<SparklinePoint> {
    if (values.size < 2) return emptyList()

    // 先除以 2，最高與最低相減才不會超出 `Double` 的範圍
    val lowest = values.min() / 2
    val range = maxOf(values.max() / 2 - lowest, 0.5)
    return values.mapIndexed { index, value ->
        val ratio = ((value / 2 - lowest) / range).toFloat()
        SparklinePoint(
            x = width * index / values.lastIndex,
            y = height - inset - ratio * (height - inset * 2),
        )
    }
}

/**
 * 圈狀圖的一段，由十二點鐘方向順時針計算
 *
 * @property startAngle 開始的角度
 * @property sweepAngle 涵蓋的角度；0 時不畫
 */
internal data class DonutSweep(val startAngle: Float, val sweepAngle: Float)

/**
 * 依占比分配圈狀圖每一段的角度；負值沒有占比，以 0 計算
 *
 * @param values 依顯示順序的數值
 * @return 和 [values] 順序相同的角度，合計是一整圈；沒有正值時全部是 0
 */
internal fun donutSweeps(values: List<Double>): List<DonutSweep> {
    val largest = values.maxOrNull() ?: return emptyList()
    if (largest <= 0) return values.map { DonutSweep(startAngle = 0f, sweepAngle = 0f) }

    // 先換成和最大值的比例，加總才不會超出 `Double` 的範圍
    val weights = values.map { maxOf(0.0, it) / largest }
    val total = weights.sum()
    var start = 0.0
    return weights.map { weight ->
        val sweep = weight / total * FULL_CIRCLE
        DonutSweep(start.toFloat(), sweep.toFloat()).also { start += sweep }
    }
}

/**
 * 把圈狀圖一段的側邊往內縮的距離換成角度；內圈與外圈各算一次，空隙的兩側才會平行
 *
 * @param inset 往內縮的距離
 * @param radius 圓弧的半徑
 * @param sweepAngle 這一段涵蓋的角度
 * @return 往內縮的角度，兩側合計最多占這一段的一半，很小的區段才不會消失
 */
internal fun donutInsetAngle(
    inset: Float,
    radius: Float,
    sweepAngle: Float,
): Float {
    val largest = sweepAngle / 4
    if (radius <= inset) return largest
    return minOf(Math.toDegrees(asin(inset / radius).toDouble()).toFloat(), largest)
}

/**
 * 依筆數選擇熱度圖一格的深淺，1 筆是最淺，[maxCount] 筆是最深
 *
 * @param count 這一格的筆數
 * @param maxCount 整張圖最高的筆數
 * @return 0 到 4，數字越大越深；0 筆時為 `null`
 */
internal fun heatmapDepth(count: Int, maxCount: Int): Int? {
    if (count <= 0) return null
    if (maxCount <= 1) return DEEPEST_HEATMAP_LEVEL
    val ratio = (count - 1).toDouble() / (maxCount - 1)
    return (ratio * DEEPEST_HEATMAP_LEVEL).roundToInt().coerceIn(0, DEEPEST_HEATMAP_LEVEL)
}
