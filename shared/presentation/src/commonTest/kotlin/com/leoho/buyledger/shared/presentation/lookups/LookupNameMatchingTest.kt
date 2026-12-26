package com.leoho.buyledger.shared.presentation.lookups

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試以名稱挑選主檔項目的規則 */
class LookupNameMatchingTest {

    /** 驗證同一個名稱有兩種 Unicode 寫法時逐字相同的優先，沒有逐字相同的才取第一個同名的 */
    @Test
    fun firstNamed_同名但寫法不同_逐字相同的優先() {
        // Given
        val composed = "Caf\u00e9"
        val decomposed = "Cafe\u0301"
        val both = listOf(composed, decomposed)

        // When
        val found = listOf(
            both.firstNamed(composed) { it },
            both.firstNamed(decomposed) { it },
            listOf(composed).firstNamed(decomposed) { it },
            both.firstNamed("Tea") { it },
        )

        // Then
        assertEquals(listOf(composed, decomposed, composed, null), found)
    }
}
