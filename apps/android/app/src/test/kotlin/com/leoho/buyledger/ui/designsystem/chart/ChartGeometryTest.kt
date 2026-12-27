package com.leoho.buyledger.ui.designsystem.chart

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試圖表的位置、抽稀與分級，邊界和 iOS 相同 */
class ChartGeometryTest {

    /** 驗證可以捲動時依寬度決定長條的數量，最少一條而且不超過全部 */
    @Test
    fun visibleBarCount_可以捲動_依寬度限制數量() {
        // Given
        val countsByWidth = mapOf(330f to 7, 308f to 7, 307f to 6, 20f to 1, 2_000f to 30)

        // When
        val counts = countsByWidth.mapValues { (width, _) ->
            visibleBarCount(total = 30, viewportWidth = width, minBarWidth = 44f, isScrollEnabled = true)
        }

        // Then
        assertEquals(countsByWidth, counts)
    }

    /** 驗證不能捲動、還沒有寬度或沒有資料時不限制數量 */
    @Test
    fun visibleBarCount_不需要限制_是全部而且至少是一() {
        // When
        val counts = listOf(
            visibleBarCount(total = 30, viewportWidth = 330f, minBarWidth = 44f, isScrollEnabled = false),
            visibleBarCount(total = 30, viewportWidth = 0f, minBarWidth = 44f, isScrollEnabled = true),
            visibleBarCount(total = 0, viewportWidth = 330f, minBarWidth = 44f, isScrollEnabled = true),
        )

        // Then
        assertEquals(listOf(30, 30, 1), counts)
    }

    /** 驗證最後取到的標籤離最後一筆太近時，以最後一筆取代它 */
    @Test
    fun stridedLabelIndices_標準間距_依寬度抽稀並保留最後一筆() {
        // When
        val indices = stridedLabelIndices(total = 12, chartWidth = 330f, minSpacing = 28f)

        // Then
        assertEquals(listOf(0, 2, 4, 6, 8, 11), indices)
    }

    /** 驗證間距放大後，標籤的間隔加大 */
    @Test
    fun stridedLabelIndices_大字級的間距_加大抽稀的間隔() {
        // When
        val indices = stridedLabelIndices(total = 12, chartWidth = 330f, minSpacing = 76f)

        // Then
        assertEquals(listOf(0, 3, 6, 11), indices)
    }

    /** 驗證剛好取到最後一筆，或寬度足夠時，不改動標籤 */
    @Test
    fun stridedLabelIndices_剛好取到最後一筆_不取代也不重複() {
        // When
        val everyThird = stridedLabelIndices(total = 13, chartWidth = 330f, minSpacing = 60f)
        val all = stridedLabelIndices(total = 4, chartWidth = 330f, minSpacing = 28f)

        // Then
        assertEquals(listOf(0, 3, 6, 9, 12), everyThird)
        assertEquals(listOf(0, 1, 2, 3), all)
    }

    /** 驗證沒有資料時沒有標籤，只有一筆時保留它 */
    @Test
    fun stridedLabelIndices_沒有資料或只有一筆_不會補上不存在的標籤() {
        // When
        val empty = stridedLabelIndices(total = 0, chartWidth = 330f, minSpacing = 28f)
        val single = stridedLabelIndices(total = 1, chartWidth = 330f, minSpacing = 76f)
        val narrow = stridedLabelIndices(total = 1, chartWidth = 10f, minSpacing = 76f)

        // Then
        assertEquals(listOf(emptyList(), listOf(0), listOf(0)), listOf(empty, single, narrow))
    }

    /** 驗證放不下兩個標籤時只有第一筆與最後一筆 */
    @Test
    fun stridedLabelIndices_放不下兩個標籤_只保留首尾() {
        // When
        val indices = stridedLabelIndices(total = 12, chartWidth = 150f, minSpacing = 101f)

        // Then
        assertEquals(listOf(0, 11), indices)
    }

    /** 驗證相鄰標籤的距離不小於要求的間距 */
    @Test
    fun stridedLabelIndices_各種筆數與寬度_相鄰標籤都有足夠的間距() {
        for (total in 2..60) {
            for (width in 60..700 step 40) {
                // When
                val indices = stridedLabelIndices(total, width.toFloat(), minSpacing = 28f)

                // Then
                val slotWidth = width.toFloat() / total
                val narrowest = indices.zipWithNext { first, second -> (second - first) * slotWidth }.min()
                assertTrue(narrowest > 28f - 0.01f, "$total 筆、寬 $width：$indices")
                assertEquals(total - 1, indices.last())
            }
        }
    }

    /** 驗證標籤依對齊方式展開，超出邊緣時移回圖內 */
    @Test
    fun axisLabelStart_各種對齊方式_不超出圖表邊緣() {
        // When
        val starts = listOf(
            axisLabelStart(barCenter = 50f, labelWidth = 20f, chartWidth = 100f, AxisLabelAnchor.START),
            axisLabelStart(barCenter = 50f, labelWidth = 20f, chartWidth = 100f, AxisLabelAnchor.CENTER),
            axisLabelStart(barCenter = 50f, labelWidth = 20f, chartWidth = 100f, AxisLabelAnchor.END),
            axisLabelStart(barCenter = 5f, labelWidth = 20f, chartWidth = 100f, AxisLabelAnchor.CENTER),
            axisLabelStart(barCenter = 95f, labelWidth = 20f, chartWidth = 100f, AxisLabelAnchor.CENTER),
            axisLabelStart(barCenter = 50f, labelWidth = 120f, chartWidth = 100f, AxisLabelAnchor.CENTER),
        )

        // Then
        assertEquals(listOf(50f, 40f, 30f, 0f, 80f, 0f), starts)
    }

    /** 驗證正值由 0 往上，負值由 0 往下，0 沒有高度 */
    @Test
    fun barSpans_有正有負_由零的位置往兩側延伸() {
        // When
        val spans = barSpans(listOf(30.0, -10.0, 0.0, 15.0), height = 80f)

        // Then
        assertEquals(listOf(BarSpan(0f, 60f), BarSpan(60f, 80f), BarSpan(60f, 60f), BarSpan(30f, 60f)), spans)
    }

    /** 驗證全部是正值時由底部開始，全部是負值時由頂端開始，單筆資料佔滿高度 */
    @Test
    fun barSpans_只有正值或只有負值_仍從零開始() {
        // When
        val positive = barSpans(listOf(50.0, 100.0), height = 80f)
        val negative = barSpans(listOf(-50.0, -100.0), height = 80f)
        val single = barSpans(listOf(3.0), height = 80f)

        // Then
        assertEquals(listOf(BarSpan(40f, 80f), BarSpan(0f, 80f)), positive)
        assertEquals(listOf(BarSpan(0f, 40f), BarSpan(0f, 80f)), negative)
        assertEquals(listOf(BarSpan(0f, 80f)), single)
    }

    /** 驗證沒有資料、全部是 0 與 `Double` 的極值都算得出位置 */
    @Test
    fun barSpans_沒有資料或極端的數值_不會算出無效的位置() {
        // When
        val empty = barSpans(emptyList(), height = 80f)
        val zeros = barSpans(listOf(0.0, 0.0), height = 80f)
        val extremes = barSpans(listOf(Double.MAX_VALUE, -Double.MAX_VALUE), height = 80f)

        // Then
        assertEquals(emptyList(), empty)
        assertEquals(listOf(BarSpan(80f, 80f), BarSpan(80f, 80f)), zeros)
        assertEquals(listOf(BarSpan(0f, 40f), BarSpan(40f, 80f)), extremes)
    }

    /** 驗證走勢圖的點平均分布，最高與最低和邊緣保留距離 */
    @Test
    fun sparklinePoints_有起伏的數值_平均分布並保留上下距離() {
        // When
        val points = sparklinePoints(listOf(10.0, 30.0, 20.0), width = 100f, height = 40f, inset = 2f)

        // Then
        assertEquals(listOf(SparklinePoint(0f, 38f), SparklinePoint(50f, 2f), SparklinePoint(100f, 20f)), points)
    }

    /** 驗證全部相同時是底部的水平線，相差不到 1 時不放大成完整的起伏 */
    @Test
    fun sparklinePoints_數值幾乎相同_不放大變化() {
        // When
        val equal = sparklinePoints(listOf(5.0, 5.0), width = 100f, height = 40f, inset = 2f)
        val close = sparklinePoints(listOf(5.0, 5.5), width = 100f, height = 40f, inset = 2f)

        // Then
        assertEquals(listOf(38f, 38f), equal.map { it.y })
        assertEquals(listOf(38f, 20f), close.map { it.y })
    }

    /** 驗證少於兩個數值時不畫線，負值與 `Double` 的極值都算得出位置 */
    @Test
    fun sparklinePoints_數值太少或極端_不會算出無效的位置() {
        // When
        val empty = sparklinePoints(emptyList(), width = 100f, height = 40f, inset = 2f)
        val single = sparklinePoints(listOf(5.0), width = 100f, height = 40f, inset = 2f)
        val extremes =
            sparklinePoints(listOf(-Double.MAX_VALUE, Double.MAX_VALUE), width = 100f, height = 40f, inset = 2f)

        // Then
        assertEquals(emptyList(), empty + single)
        assertEquals(listOf(38f, 2f), extremes.map { it.y })
    }

    /** 驗證依占比由十二點鐘方向分配，0 與負值不占角度 */
    @Test
    fun donutSweeps_含有零與負值_只分配給正值() {
        // When
        val sweeps = donutSweeps(listOf(1.0, 0.0, 2.0, -5.0, 1.0))

        // Then
        val expected = listOf(
            DonutSweep(0f, 90f),
            DonutSweep(90f, 0f),
            DonutSweep(90f, 180f),
            DonutSweep(270f, 0f),
            DonutSweep(270f, 90f),
        )
        assertEquals(expected, sweeps)
    }

    /** 驗證沒有正值時都不畫，只有一段時是一整圈，極大的數值不會溢位 */
    @Test
    fun donutSweeps_沒有正值或只有一段_不會算出無效的角度() {
        // When
        val empty = donutSweeps(emptyList())
        val zeros = donutSweeps(listOf(0.0, -1.0))
        val single = donutSweeps(listOf(0.0, 420.0))
        val extremes = donutSweeps(listOf(Double.MAX_VALUE, Double.MAX_VALUE))

        // Then
        assertEquals(emptyList(), empty)
        assertEquals(listOf(0f, 0f), zeros.map { it.sweepAngle })
        assertEquals(listOf(0f, 360f), single.map { it.sweepAngle })
        assertEquals(listOf(180f, 180f), extremes.map { it.sweepAngle })
    }

    /** 驗證內圈往內縮的角度比外圈大，很小的區段至少保留一半 */
    @Test
    fun donutInsetAngle_不同的半徑與角度_空隙平行而且區段不會消失() {
        // When
        val outer = donutInsetAngle(inset = 1f, radius = 75f, sweepAngle = 90f)
        val inner = donutInsetAngle(inset = 1f, radius = 51f, sweepAngle = 90f)
        val tiny = donutInsetAngle(inset = 1f, radius = 75f, sweepAngle = 0.4f)
        val collapsed = donutInsetAngle(inset = 1f, radius = 0f, sweepAngle = 90f)

        // Then
        assertEquals(0.764f, outer, absoluteTolerance = 0.001f)
        assertEquals(1.124f, inner, absoluteTolerance = 0.001f)
        assertEquals(0.1f, tiny, absoluteTolerance = 0.0001f)
        assertEquals(22.5f, collapsed)
    }

    /** 驗證 0 筆沒有深淺，1 筆最淺，最高的筆數最深，剛好在兩級中間時取較深的一級 */
    @Test
    fun heatmapDepth_最高超過一筆_由淺到深分成五級() {
        // When
        val fiveOrders = (0..5).map { heatmapDepth(it, maxCount = 5) }
        val nineOrders = (1..9).map { heatmapDepth(it, maxCount = 9) }

        // Then
        assertEquals(listOf(null, 0, 1, 2, 3, 4), fiveOrders)
        assertEquals(listOf<Int?>(0, 1, 1, 2, 2, 3, 3, 4, 4), nineOrders)
    }

    /** 驗證最高只有一筆時直接是最深，沒有訂單時仍沒有深淺 */
    @Test
    fun heatmapDepth_最高只有一筆_是最深的一級() {
        assertEquals(4, heatmapDepth(1, maxCount = 1))
        assertEquals(4, heatmapDepth(1, maxCount = 0))
        assertNull(heatmapDepth(0, maxCount = 1))
        assertNull(heatmapDepth(-1, maxCount = 5))
    }
}
