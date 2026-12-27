package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlin.test.Test
import kotlin.test.assertEquals

/** 兩筆訂單能不能合併 */
class OrderMergeEligibilityTest {

    // spectra-scenario: order-merge / Candidate eligibility filtering
    // spectra-scenario: condition-readability / Merge eligibility is evaluated by a named predicate
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table / Targeted rule truth table
    /** 驗證只有同幣別、同客戶而且狀態可合併的另一筆訂單可以併入 */
    @Test
    fun canMergeInto_各種候選訂單_只接受同幣別同客戶且可合併的() {
        // Given
        val yen = CurrencyCode("JPY")
        val primary = makeOrder(id = "O1", customerName = COMPOSED_NAME, status = OrderStatus.SHIPPING)
            .copy(currency = yen)
        val sameCustomer = makeOrder(customerName = DECOMPOSED_NAME, status = OrderStatus.PURCHASED)
            .copy(currency = yen)
        val candidates = listOf(
            sameCustomer.copy(id = "O2") to true,
            sameCustomer.copy(id = "O3", status = OrderStatus.MERGED) to false,
            sameCustomer.copy(id = "O4", status = OrderStatus.CANCELLED) to false,
            sameCustomer.copy(id = "O5", currency = CurrencyCode("KRW")) to false,
            sameCustomer.copy(id = "O6", customer = sameCustomer.customer.copy(name = "Bob")) to false,
            primary to false,
        )

        // When
        val eligible = candidates.map { (order, _) -> order to order.canMergeInto(primary) }

        // Then
        assertEquals(candidates, eligible)
    }

    /** 驗證主訂單已經合併或取消時，任何訂單都不能併入 */
    @Test
    fun canMergeInto_主訂單不能合併_一律拒絕() {
        // Given
        val candidate = makeOrder(id = "O2")

        // When
        val results = listOf(OrderStatus.MERGED, OrderStatus.CANCELLED)
            .map { candidate.canMergeInto(makeOrder(id = "O1", status = it)) }

        // Then
        assertEquals(listOf(false, false), results)
    }
}
