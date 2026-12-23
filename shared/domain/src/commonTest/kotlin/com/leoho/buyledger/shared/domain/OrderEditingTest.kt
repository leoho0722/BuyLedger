package com.leoho.buyledger.shared.domain

import kotlin.test.Test
import kotlin.test.assertEquals

/** 改名與移除時比對名稱的單元測試；其他規則由 `order-mutation` 對照檔驗證 */
class OrderEditingTest {

    /** 驗證訂單上的名稱和舊名稱只有寫法不同時也會改名 */
    @Test
    fun renaming_名稱的兩種寫法_視為同一個名稱() {
        // Given
        val order = makeOrder(
            categories = listOf(DECOMPOSED_NAME),
            campaignNames = listOf(DECOMPOSED_NAME),
            feeEntries = listOf(makeRateFee(DECOMPOSED_NAME, decimal("0.05"))),
        )

        // When
        val renamed = order
            .renamingCategory(COMPOSED_NAME, "new")
            .renamingCampaign(COMPOSED_NAME, "new")
            .renamingFeeItem(COMPOSED_NAME, "new")

        // Then
        val expected = order.copy(
            categories = listOf("new"),
            campaignNames = listOf("new"),
            feeEntries = listOf(makeRateFee("new", decimal("0.05"))),
        )
        assertEquals(expected, renamed)
    }

    /** 驗證費用改成的新名稱和另一筆費用只有寫法不同時，兩筆合成一筆 */
    @Test
    fun renamingFeeItem_新名稱是另一筆費用的不同寫法_合併成一筆() {
        // Given
        val order = makeOrder(
            feeEntries = listOf(
                makeRateFee(COMPOSED_NAME, decimal("0.05")),
                makeRateFee("Fee", decimal("0.03")),
            ),
        )

        // When
        val renamed = order.renamingFeeItem("Fee", DECOMPOSED_NAME)

        // Then
        assertEquals(listOf(makeRateFee(COMPOSED_NAME, decimal("0.08"))), renamed.feeEntries)
    }

    /** 驗證移除開團時，只有寫法不同的名稱也會移除 */
    @Test
    fun removingCampaign_名稱的兩種寫法_移除() {
        // Given
        val order = makeOrder(campaignNames = listOf("other", DECOMPOSED_NAME))

        // When
        val result = order.removingCampaign(COMPOSED_NAME)

        // Then
        assertEquals(listOf("other"), result.campaignNames)
    }
}
