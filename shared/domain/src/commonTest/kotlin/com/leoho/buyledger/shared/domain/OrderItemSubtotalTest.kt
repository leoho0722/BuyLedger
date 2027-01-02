package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import kotlin.test.Test
import kotlin.test.assertEquals

/** 商品小計的單元測試 */
class OrderItemSubtotalTest {

    /** 驗證小計是單價乘以數量，小數不捨入 */
    @Test
    fun subtotal_單價有小數_乘以數量且不捨入() {
        // Given
        val item = LedgerOrderItem(id = "1", name = "Tote", quantity = 3, unitPrice = decimal("12.345"))

        // When
        val subtotal = item.subtotal

        // Then
        assertEquals(decimal("37.035"), subtotal)
    }
}
