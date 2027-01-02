package com.leoho.buyledger.shared.parity

import kotlin.test.Test
import kotlin.test.assertEquals

/** `NaturalAsciiCollator` 的單元測試 */
class NaturalAsciiCollatorTest {

    // spectra-scenario: financial-formula-parity / Two names that differ only in case
    /** 驗證數字依數值比較、字母不分大小寫，只差大小寫時小寫在前 */
    @Test
    fun compare_含數字與大小寫的名稱_和iOS的順序相同() {
        // Given
        val names = listOf("Item 10", "banana", "Item", "Apple", "item", "Item 2")

        // When
        val sorted = names.sortedWith(NaturalAsciiCollator()::compare)

        // Then
        assertEquals(listOf("Apple", "banana", "item", "Item", "Item 2", "Item 10"), sorted)
    }
}
