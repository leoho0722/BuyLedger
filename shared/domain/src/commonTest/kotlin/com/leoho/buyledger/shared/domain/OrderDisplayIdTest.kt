package com.leoho.buyledger.shared.domain

import kotlin.test.Test
import kotlin.test.assertEquals

/** 訂單顯示編號的單元測試 */
class OrderDisplayIdTest {

    /** 驗證編號超過 15 個字元時只取前 15 個，不超過時是完整的編號 */
    @Test
    fun displayId_長短不同的編號_最多取前15個字元() {
        // Given
        val identifiers = listOf("A0001", "123456789012345", "1B9D6BCD-BBFD-4B2D-9B5D-AB8DFBBD4BED")

        // When
        val displayed = identifiers.map { makeOrder(id = it).displayId }

        // Then
        assertEquals(listOf("A0001", "123456789012345", "1B9D6BCD-BBFD-4"), displayed)
    }
}
