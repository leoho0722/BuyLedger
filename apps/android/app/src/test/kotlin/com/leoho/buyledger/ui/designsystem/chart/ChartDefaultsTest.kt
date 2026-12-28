package com.leoho.buyledger.ui.designsystem.chart

import androidx.compose.ui.graphics.Color
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試圖表顏色的對比 */
class ChartDefaultsTest {

    /** 驗證淺色外觀的前三級使用黑色數字、後兩級使用白色，深色外觀全部使用白色，和 iOS 的色票相同 */
    @Test
    fun heatmapNumeralColor_兩種外觀的五級底色_和iOS的數字顏色相同() {
        // Given
        val lightLevels = listOf(0xFFDBECFF, 0xFFA2C9F5, 0xFF5897DB, 0xFF195EA8, 0xFF003670)
        val darkLevels = listOf(0xFF19232E, 0xFF1F354C, 0xFF214975, 0xFF185BA3, 0xFF116FD6)

        // When
        val lightNumerals = lightLevels.map { ChartDefaults.heatmapNumeralColor(Color(it)) }
        val darkNumerals = darkLevels.map { ChartDefaults.heatmapNumeralColor(Color(it)) }

        // Then
        assertEquals(List(3) { Color.Black } + List(2) { Color.White }, lightNumerals)
        assertEquals(List(5) { Color.White }, darkNumerals)
    }
}
