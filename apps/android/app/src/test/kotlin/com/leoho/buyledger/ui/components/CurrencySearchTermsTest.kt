package com.leoho.buyledger.ui.components

import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試幣別選擇器可以搜尋的文字 */
class CurrencySearchTermsTest {

    // spectra-scenario: option-picker / Filter options by search text
    /** 驗證正體中文可以用代碼與中文名稱找到幣別 */
    @Test
    fun currencySearchTerms_正體中文_包含代碼與中文名稱() {
        // When
        val terms = currencySearchTerms("TWD", Locale.TAIWAN)

        // Then
        assertEquals("TWD", terms.first())
        assertTrue(terms.any { "新台" in it }, "$terms")
    }

    // spectra-scenario: option-picker / Filter options by search text
    /** 驗證英文的選項只顯示代碼，仍可以用完整的名稱找到幣別 */
    @Test
    fun currencySearchTerms_英文_包含完整的名稱() {
        // When
        val terms = currencySearchTerms("TWD", Locale.US)

        // Then
        assertTrue(terms.any { "Taiwan" in it }, "$terms")
    }

    /** 驗證系統不認得的幣別只能用代碼搜尋，沒有空白的文字 */
    @Test
    fun currencySearchTerms_沒有名稱的代碼_只有代碼() {
        assertEquals(listOf("ZZZZ"), currencySearchTerms("ZZZZ", Locale.TAIWAN))
        assertEquals(listOf("ZZZZ"), currencySearchTerms("ZZZZ", Locale.US))
    }
}
