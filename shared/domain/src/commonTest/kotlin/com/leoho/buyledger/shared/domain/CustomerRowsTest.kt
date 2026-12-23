package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.NameCollator
import kotlin.test.Test
import kotlin.test.assertEquals

/** 客戶名單比對與排列名稱的單元測試；其他規則由 `customer-rows` 對照檔驗證 */
class CustomerRowsTest {

    /** 任何名稱都視為相同，讓結果只取決於 code point */
    private val equalCollator = NameCollator { _, _ -> 0 }

    // spectra-scenario: financial-formula-parity / A customer name in composed and decomposed form
    /** 驗證客戶名稱只有寫法不同時合成一列，採用第一筆訂單的寫法 */
    @Test
    fun build_客戶名稱的兩種寫法_合成一列() {
        // Given
        val orders = listOf(
            makeOrder(id = "a", customerName = DECOMPOSED_NAME, chargedAmount = decimal("100")),
            makeOrder(id = "b", customerName = COMPOSED_NAME, chargedAmount = decimal("200")),
        )

        // When
        val rows = CustomerRows.build(orders, equalCollator)

        // Then
        assertEquals(listOf(DECOMPOSED_NAME), rows.map(CustomerRow::name))
        assertEquals(listOf(2), rows.map(CustomerRow::orderCount))
        assertEquals(listOf(decimal("300")), rows.map(CustomerRow::totalSpent))
    }

    // spectra-scenario: financial-formula-parity / Names that only their code points distinguish
    /** 驗證消費相同而排序規則分不出先後時，code point 較小的 U+FF21 排在 emoji 之前 */
    @Test
    fun build_消費相同而且排序規則視為相同_較小的CodePoint在前() {
        // Given
        val orders = listOf("\uD83D\uDE00", "\uFF21").map { name ->
            makeOrder(id = name, customerName = name, chargedAmount = decimal("100"))
        }

        // When
        val rows = CustomerRows.build(orders, equalCollator)

        // Then
        assertEquals(listOf("\uFF21", "\uD83D\uDE00"), rows.map(CustomerRow::name))
    }
}
