package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 合併訂單時比對名稱的單元測試；其他規則由 `order-mutation` 對照檔驗證 */
class OrderMergingTest {

    // spectra-scenario: financial-formula-parity / Merging fee entries whose names differ only in form
    /** 驗證費用名稱只有寫法不同時合成一筆，保留主訂單的寫法 */
    @Test
    fun merged_費用名稱的兩種寫法_合成一筆() {
        // Given
        val primary = makeOrder(
            chargedAmount = decimal("1000"),
            feeEntries = listOf(makeRateFee(COMPOSED_NAME, decimal("0.05"))),
        )
        val secondary = makeOrder(
            chargedAmount = decimal("1000"),
            feeEntries = listOf(makeRateFee(DECOMPOSED_NAME, decimal("0.03"))),
        )

        // When
        val merged = merge(primary, secondary)

        // Then
        assertEquals(listOf(makeRateFee(COMPOSED_NAME, decimal("0.04"))), merged.feeEntries)
    }

    /** 驗證類別與開團只有寫法不同時不重複列出 */
    @Test
    fun merged_類別與開團的兩種寫法_保留主訂單的寫法() {
        // Given
        val primary = makeOrder(categories = listOf(DECOMPOSED_NAME), campaignNames = listOf(COMPOSED_NAME))
        val secondary = makeOrder(categories = listOf(COMPOSED_NAME), campaignNames = listOf(DECOMPOSED_NAME))

        // When
        val merged = merge(primary, secondary)

        // Then
        assertEquals(listOf(DECOMPOSED_NAME), merged.categories)
        assertEquals(listOf(COMPOSED_NAME), merged.campaignNames)
    }

    /** 驗證付款方式只有寫法不同時視為同一種，保留主訂單的付款方式與對帳狀態 */
    @Test
    fun merged_付款方式的兩種寫法_沿用主訂單() {
        // Given
        val primary = makeOrder(paymentMethod = COMPOSED_NAME).copy(reconciliationStatus = "Primary")
        val secondary = makeOrder(paymentMethod = DECOMPOSED_NAME).copy(reconciliationStatus = "Secondary")

        // When
        // 只有副訂單的寫法算無卡付款：沒有把兩種寫法視為相同時，會改用副訂單的付款方式
        val merged = primary.merged(
            secondary,
            now = Instant.fromEpochMilliseconds(0),
            isCardless = { it == DECOMPOSED_NAME },
        )

        // Then
        assertEquals(COMPOSED_NAME, merged.paymentMethod)
        assertEquals("Primary", merged.reconciliationStatus)
    }

    /**
     * 把副訂單併入主訂單；合併時間是紀元零點，所有付款方式都不視為無卡付款
     *
     * @param primary 主訂單
     * @param secondary 副訂單
     * @return 合併後的訂單
     */
    private fun merge(primary: LedgerOrder, secondary: LedgerOrder): LedgerOrder =
        primary.merged(secondary, now = Instant.fromEpochMilliseconds(0), isCardless = { false })
}
