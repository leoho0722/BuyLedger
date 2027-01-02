package com.leoho.buyledger.ui.format

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試系統字型能不能顯示貨幣符號的判斷 */
class CurrencyGlyphTest {

    /** 驗證常用的貨幣符號在支援的每一版 Android 都能顯示，不會誤判成沒有而改用代碼 */
    @Test
    fun systemFontHasGlyph_常用的貨幣符號_都能顯示() {
        // When
        val missing = "$¥€£₩￦₫₪₹₱".filterNot(::systemFontHasGlyph)

        // Then
        assertEquals("", missing)
    }

    /** 驗證 Unicode 沒有定義的字元判斷成無法顯示 */
    @Test
    fun systemFontHasGlyph_沒有定義的字元_無法顯示() {
        // When
        val hasGlyph = systemFontHasGlyph('\u20CF')

        // Then
        assertFalse(hasGlyph)
    }
}
