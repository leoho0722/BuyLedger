package com.leoho.buyledger.ui.designsystem

import com.leoho.buyledger.ui.designsystem.chart.ChartDefaults
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試色盤上的文字看得清楚，熱度圖的深淺分得出來 */
class LedgerPaletteTest {

    /** 淺色與深色的色盤 */
    private val palettes = listOf(LedgerPalette.light, LedgerPalette.dark)

    // spectra-scenario: leokit-adoption / Text on the palette colors
    /** 驗證主要卡片漸層的兩端和文字都有足夠的對比 */
    @Test
    fun onHero_漸層的兩端_對比至少4點5() {
        // When
        val contrasts = palettes.flatMap { palette ->
            listOf(palette.heroStart, palette.heroEnd).map { contrastRatio(palette.onHero, it) }
        }

        // Then
        assertTrue(contrasts.all { it >= MINIMUM_TEXT_CONTRAST }, "$contrasts")
    }

    // spectra-scenario: leokit-adoption / Text on the palette colors
    /** 驗證熱度圖每一級的底色和上面的數字都有足夠的對比 */
    @Test
    fun heatmap_每一級底色與數字_對比至少4點5() {
        // When
        val contrasts = palettes.flatMap { palette ->
            palette.heatmap.map { contrastRatio(ChartDefaults.heatmapNumeralColor(it), it) }
        }

        // Then
        assertTrue(contrasts.all { it >= MINIMUM_TEXT_CONTRAST }, "$contrasts")
    }

    // spectra-scenario: design-system-color-contrast / Adjacent density levels are distinguishable
    /** 驗證熱度圖相鄰兩級的底色分得出深淺 */
    @Test
    fun heatmap_相鄰兩級底色_對比至少1點2() {
        // Given
        val appearances = listOf("淺色" to LedgerPalette.light, "深色" to LedgerPalette.dark)

        // When
        val insufficient = appearances.flatMap { (appearance, palette) ->
            palette.heatmap.zipWithNext().mapIndexedNotNull { index, (lower, upper) ->
                val ratio = contrastRatio(lower, upper)
                "$appearance 第 ${index + 1} 與第 ${index + 2} 級: $ratio".takeIf { ratio < MINIMUM_LEVEL_CONTRAST }
            }
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 測試共用的標準 */
    private companion object {

        /** 一般大小的文字需要的對比 */
        const val MINIMUM_TEXT_CONTRAST = 4.5f

        /** 熱度圖相鄰兩級肉眼分得出來的對比 */
        const val MINIMUM_LEVEL_CONTRAST = 1.2f
    }
}
