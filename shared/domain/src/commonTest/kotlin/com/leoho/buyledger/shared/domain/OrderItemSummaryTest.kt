package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 商品摘要的單元測試 */
class OrderItemSummaryTest {

    /** 驗證每項商品依順序各占一行，寫成名稱與數量 */
    @Test
    fun itemSummary_多項商品_每項一行() {
        // Given
        val order = makeOrder().copy(
            items = listOf(
                LedgerOrderItem(id = "1", name = "Tote", quantity = 2, unitPrice = decimal("10")),
                LedgerOrderItem(id = "2", name = "Cap", quantity = 1, unitPrice = decimal("5")),
            ),
        )

        // When
        val summary = order.itemSummary

        // Then
        assertEquals("Tote x2\nCap x1", summary)
    }

    /** 驗證沒有商品時沒有摘要 */
    @Test
    fun itemSummary_沒有商品_沒有摘要() {
        // Given
        val order = makeOrder()

        // When
        val summary = order.itemSummary

        // Then
        assertNull(summary)
    }
}
