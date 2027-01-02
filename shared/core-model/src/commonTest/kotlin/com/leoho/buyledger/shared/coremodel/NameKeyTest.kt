package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals

/** `nameKey` 的單元測試 */
class NameKeyTest {

    /** 驗證「が」的兩種寫法視為同一個名稱 */
    @Test
    fun nameKey_同一個字的兩種寫法_結果相同() {
        // Given
        val composed = "\u304C"
        val decomposed = "\u304B\u3099"

        // When / Then
        assertNotEquals(composed, decomposed)
        assertEquals(nameKey(composed), nameKey(decomposed))
    }

    // spectra-scenario: financial-formula-parity / A Korean syllable in three forms
    /** 驗證韓文音節的三種寫法視為同一個名稱：一個字元、音節加尾音，以及分開的三個字母 */
    @Test
    fun nameKey_韓文音節的三種寫法_結果相同() {
        // Given
        val syllable = "\uAC01"
        val syllableWithTrailingConsonant = "\uAC00\u11A8"
        val letters = "\u1100\u1161\u11A8"

        // When
        val keys = listOf(syllable, syllableWithTrailingConsonant, letters).map(::nameKey)

        // Then
        assertEquals(1, keys.distinct().size)
    }

    /** 驗證只是外觀相近的名稱仍是不同的名稱 */
    @Test
    fun nameKey_全形與半形字母_結果不同() {
        assertNotEquals(nameKey("A"), nameKey("\uFF21"))
    }
}
