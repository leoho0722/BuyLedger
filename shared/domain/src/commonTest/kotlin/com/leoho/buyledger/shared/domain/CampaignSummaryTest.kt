package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.NameCollator
import kotlin.test.Test
import kotlin.test.assertEquals

/** 開團彙總比對名稱與批次彙總的單元測試；其他規則由 `campaign-summary` 對照檔驗證 */
class CampaignSummaryTest {

    /** 依 `String.compareTo` 比較名稱的排序規則 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 驗證批次彙總和逐一彙總相同，重複的名稱不重複計算，沒有訂單的開團也有一筆 */
    @Test
    fun batch_多個開團_和逐一彙總相同() {
        // Given
        val orders = listOf(
            makeOrder(id = "a", chargedAmount = decimal("100"), campaignNames = listOf("Spring", "Summer")),
            makeOrder(id = "b", chargedAmount = decimal("200"), campaignNames = listOf("Summer")),
            makeOrder(id = "m", chargedAmount = decimal("300"), campaignNames = listOf("Spring"))
                .copy(mergedSourceIds = listOf("x", "y")),
            makeOrder(id = "c", chargedAmount = decimal("400"), campaignNames = listOf("Other")),
        )
        val names = listOf("Spring", "Summer", "Winter", "Summer")

        // When
        val summaries = CampaignSummary.batch(names, orders, collator)

        // Then
        assertEquals(names.associateWith { CampaignSummary.of(it, orders, collator) }, summaries)
        val memberIds = summaries.mapValues { (_, summary) -> summary.memberOrders.map(LedgerOrder::id) }
        assertEquals(
            mapOf("Spring" to listOf("a"), "Summer" to listOf("a", "b"), "Winter" to emptyList()),
            memberIds,
        )
    }

    /** 驗證件數合計超過 32 位元整數時不會變成負數 */
    @Test
    fun of_件數合計超過三十二位元_照實相加() {
        // Given
        val items = listOf("a", "b").map { LedgerOrderItem(it, name = it, Int.MAX_VALUE, unitPrice = decimal("1")) }
        val order = makeOrder(campaignNames = listOf("Spring")).copy(items = items)

        // When
        val summary = CampaignSummary.of("Spring", listOf(order), collator)

        // Then
        assertEquals(4_294_967_294, summary.totalItemQuantity)
        assertEquals(listOf(4_294_967_294), summary.distribution.map { it.totalQuantity })
    }

    /** 驗證開團與客戶名稱只有寫法不同時，訂單仍歸到同一個開團與同一位客戶 */
    @Test
    fun of_名稱的兩種寫法_歸到同一個開團與客戶() {
        // Given
        val orders = listOf(
            makeOrder(id = "a", customerName = DECOMPOSED_NAME, campaignNames = listOf(DECOMPOSED_NAME)),
            makeOrder(id = "b", customerName = COMPOSED_NAME, campaignNames = listOf(COMPOSED_NAME)),
        )

        // When
        val summaries = listOf(
            CampaignSummary.of(COMPOSED_NAME, orders, collator),
            CampaignSummary.batch(listOf(COMPOSED_NAME), orders, collator).getValue(COMPOSED_NAME),
        )

        // Then
        val expectedRows = listOf(DECOMPOSED_NAME to listOf("a", "b"))
        for (summary in summaries) {
            assertEquals(expectedRows, summary.distribution.map { it.customerName to it.orders.map(LedgerOrder::id) })
        }
    }
}
