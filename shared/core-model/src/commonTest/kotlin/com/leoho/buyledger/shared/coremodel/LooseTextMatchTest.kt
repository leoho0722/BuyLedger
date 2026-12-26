package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** `containsLoosely` 的單元測試 */
class LooseTextMatchTest {

    /** 驗證大小寫不同仍找得到中間的一段文字 */
    @Test
    fun containsLoosely_大小寫不同_視為相同() {
        // Given
        val text = "Muji Store"

        // When
        val isContained = text.containsLoosely("jI sT")

        // Then
        assertTrue(isContained)
    }

    /** 驗證拉丁字母的變音符號不影響比對，兩個方向都一樣 */
    @Test
    fun containsLoosely_變音符號不同_視為相同() {
        // Given
        val accented = "Caf\u00E9"
        val plain = "cafe"

        // When
        val isPlainContained = accented.containsLoosely(plain)
        val isAccentedContained = plain.containsLoosely(accented)

        // Then
        assertTrue(isPlainContained)
        assertTrue(isAccentedContained)
    }

    /** 驗證全形英數與半形英數互相找不到 */
    @Test
    fun containsLoosely_全形與半形英數_視為不同() {
        // Given
        val fullWidth = "\uFF35\uFF2E\uFF29\uFF11"
        val halfWidth = "uni1"

        // When
        val isHalfContained = fullWidth.containsLoosely(halfWidth)
        val isFullContained = halfWidth.containsLoosely(fullWidth)

        // Then
        assertFalse(isHalfContained)
        assertFalse(isFullContained)
    }

    /** 驗證日文的濁點不算變音符號，組合與分開的寫法則視為相同 */
    @Test
    fun containsLoosely_濁點不同_視為不同() {
        // Given
        val voiced = "\u304C"

        // When
        val isUnvoicedContained = voiced.containsLoosely("\u304B")
        val isDecomposedContained = voiced.containsLoosely("\u304B\u3099")

        // Then
        assertFalse(isUnvoicedContained)
        assertTrue(isDecomposedContained)
    }

    /** 驗證內容不同就找不到 */
    @Test
    fun containsLoosely_沒有這段文字_不符合() {
        // Given
        val text = "服飾"

        // When
        val isContained = text.containsLoosely("食品")

        // Then
        assertFalse(isContained)
    }

    /** 驗證空的查詢一律符合，空的文字也一樣 */
    @Test
    fun containsLoosely_空查詢_一律符合() {
        // Given
        val texts = listOf("服飾", "")

        // When
        val results = texts.map { it.containsLoosely("") }

        // Then
        assertTrue(results.all { it })
    }
}
