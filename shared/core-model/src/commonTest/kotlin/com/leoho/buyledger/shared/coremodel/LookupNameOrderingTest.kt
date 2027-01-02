package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 名稱排序的單元測試 */
class LookupNameOrderingTest {

    /** 驗證先用注入的規則，視為相同時才比 code point */
    @Test
    fun compare_規則分得出先後與分不出先後_依序使用規則與CodePoint() {
        // Given
        val ordering = LookupNameOrdering { lhs, rhs -> lhs.length.compareTo(rhs.length) }

        // When
        val sorted = listOf("ccc", "b", "aa", "a").sortedWith(ordering)

        // Then
        assertEquals(listOf("a", "b", "aa", "ccc"), sorted)
    }

    // spectra-scenario: financial-formula-parity / Names that only their code points distinguish
    /** 驗證 emoji 排在 U+FF21 之後；直接比 UTF-16 會相反 */
    @Test
    fun compare_規則視為相同的全形字母與Emoji_較小的CodePoint在前() {
        // Given
        val ordering = LookupNameOrdering { _, _ -> 0 }

        // When
        val sorted = listOf("\uD83D\uDE00", "\uFF21").sortedWith(ordering)

        // Then
        assertEquals(listOf("\uFF21", "\uD83D\uDE00"), sorted)
    }

    /** 驗證內容相同時為 0，較短的字串是較長字串的開頭時在前 */
    @Test
    fun compareCodePoints_相同與開頭相同的字串_相同為零而且較短在前() {
        assertEquals(0, compareCodePoints("名稱", "名稱"))
        assertTrue(compareCodePoints("名", "名稱") < 0)
        assertTrue(compareCodePoints("名稱", "名") > 0)
    }
}
