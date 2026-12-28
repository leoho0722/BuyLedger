package com.leoho.buyledger.ui.designsystem

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試選擇器的搜尋與選項的比對 */
class OptionFilteringTest {

    /** 代碼與可以搜尋的名稱 */
    private val names = mapOf("JPY" to "日圓", "KRW" to "韓元", "BRL" to "Réal", "USD" to "US Dollar")

    /** 驗證沒有關鍵字時保留全部選項與順序 */
    @Test
    fun matchingOptions_沒有關鍵字_保留全部選項() {
        // When
        val results = listOf("", "  ").map { search(it) }

        // Then
        assertEquals(List(2) { names.keys.toList() }, results)
    }

    /** 驗證代碼與名稱都可以搜尋，不分大小寫與重音符號 */
    @Test
    fun matchingOptions_代碼名稱與重音符號_找到符合的選項() {
        // Given
        val expectedCodes = mapOf(
            "jpy" to listOf("JPY"),
            "韓" to listOf("KRW"),
            " dollar " to listOf("USD"),
            "real" to listOf("BRL"),
            "r" to listOf("KRW", "BRL", "USD"),
            "沒有這個幣別" to emptyList(),
        )

        // When
        val results = expectedCodes.mapValues { (query, _) -> search(query) }

        // Then
        assertEquals(expectedCodes, results)
    }

    /** 驗證名稱只有 Unicode 寫法不同時是同一個選項，沒有選擇和任何名稱都不同 */
    @Test
    fun isSameOption_同一個名稱的兩種寫法_是同一個選項() {
        // Given
        val composed = "\u304C"
        val decomposed = "\u304B\u3099"

        // When／Then
        assertTrue(isSameOption(composed, decomposed))
        assertFalse(isSameOption(composed, "\u304B"))
        assertFalse(isSameOption(null, composed))
        assertTrue(isSameOption<String?>(null, null))
    }

    /**
     * 以代碼與名稱搜尋
     *
     * @param query 關鍵字
     * @return 符合的代碼
     */
    private fun search(query: String): List<String> =
        matchingOptions(names.keys.toList(), query) { listOf(it, names.getValue(it)) }
}
