package com.leoho.buyledger.shared.domain

import kotlin.test.Test
import kotlin.test.assertEquals

/** 訂單引用主檔名稱的比對與改名 */
class LookupKindTest {

    /** 四種主檔都引用分解寫法的名稱 */
    private val order = makeOrder(
        categories = listOf(DECOMPOSED_NAME),
        paymentMethod = DECOMPOSED_NAME,
    ).copy(
        orderSource = DECOMPOSED_NAME,
        reconciliationStatus = DECOMPOSED_NAME,
    )

    /** 驗證只看該種主檔的欄位，名稱只有寫法不同時也算引用 */
    @Test
    fun isReferenced_只有一個欄位引用另一種寫法_只有該種主檔視為引用() {
        // Given
        val blank = makeOrder()
        val orders = listOf(
            LookupKind.ORDER_SOURCE to blank.copy(orderSource = DECOMPOSED_NAME),
            LookupKind.CATEGORY to blank.copy(categories = listOf("other", DECOMPOSED_NAME)),
            LookupKind.PAYMENT_METHOD to blank.copy(paymentMethod = DECOMPOSED_NAME),
            LookupKind.RECONCILIATION_STATUS to blank.copy(reconciliationStatus = DECOMPOSED_NAME),
        )

        // When
        val referencingKinds = orders.map { (_, order) ->
            LookupKind.entries.filter { it.isReferenced(order, COMPOSED_NAME) }
        }

        // Then
        assertEquals(orders.map { (kind, _) -> listOf(kind) }, referencingKinds)
    }

    /** 驗證每種主檔只改自己的欄位，類別的舊名稱只有寫法不同時也會改名 */
    @Test
    fun renamingReference_名稱的兩種寫法_只改該種主檔的欄位() {
        // When
        val renamed = LookupKind.entries.map { it.renamingReference(order, COMPOSED_NAME, "new") }

        // Then
        val expected = listOf(
            order.copy(orderSource = "new"),
            order.copy(categories = listOf("new")),
            order.copy(paymentMethod = "new"),
            order.copy(reconciliationStatus = "new"),
        )
        assertEquals(expected, renamed)
    }
}
