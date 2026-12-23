package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals

/** `LocalizedStandardNameCollator` 的單元測試 */
class LocalizedStandardNameCollatorTest {

    /** 驗證數字依數值排序，只差大小寫時小寫在前 */
    @Test
    fun compare_含數字與大小寫的名稱_數值小與小寫在前() {
        // Given
        val collator = LocalizedStandardNameCollator()

        // When
        val sorted = listOf("Item 10", "Item", "item", "Item 2").sortedWith(collator::compare)

        // Then
        assertEquals(listOf("item", "Item", "Item 2", "Item 10"), sorted)
    }
}
