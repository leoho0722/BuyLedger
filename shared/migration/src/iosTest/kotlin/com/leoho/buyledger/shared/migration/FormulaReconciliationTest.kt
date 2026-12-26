package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.LedgerFailure
import com.leoho.buyledger.shared.data.LedgerFailureKind
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.RawOrderFeeEntry
import kotlin.test.Test
import kotlin.test.assertEquals

/** 公式對照入口的單元測試 */
class FormulaReconciliationTest {

    /** 要測試的公式對照入口 */
    private val reconciliation = makeFormulaReconciliation()

    /** 驗證含比例與固定費用的外幣訂單會算出每一項結果，費用依訂單上的順序排在最後 */
    @Test
    fun evaluateOrder_外幣訂單含比例與固定費用_回傳每一項結果() {
        // Given
        val order = makeOrder("A1", chargedAmount = "1770", itemCost = "1000").copy(
            currency = "JPY",
            domesticShipping = "60",
            internationalShipping = "100",
            foreignDomesticShipping = "50",
            cardlessSupplementAmount = "30",
            cardlessDeductionAmount = "100",
            feeEntries = listOf(
                RawOrderFeeEntry("Card", "rate", "foreignCardPayment", "unrounded", "0.015", "orderSource"),
                RawOrderFeeEntry("Platform", "rate", "chargedAmount", "roundUp", "0.05", "orderSource"),
                RawOrderFeeEntry("Packing", "fixedAmount", "chargedAmount", "unrounded", "20", "other"),
            ),
        )

        // When
        val result = reconciliation.evaluateOrder(order)

        // Then
        val expected = listOf(
            // 收款 1770 + 補款 30 - 折抵 100
            FormulaValue("revenue", "1700"),
            FormulaValue("itemCost", "1000"),
            FormulaValue("domesticShipping", "60"),
            FormulaValue("internationalShipping", "100"),
            FormulaValue("foreignDomesticShipping", "50"),
            FormulaValue("shippingCost", "210"),
            FormulaValue("fees", "124.75"),
            FormulaValue("totalCost", "1334.75"),
            FormulaValue("profit", "365.25"),
            FormulaValue("margin", "0.2148529412"),
            // (1000 + 50) * 0.015
            FormulaValue("feeLines#1", "15.75"),
            // 1770 * 0.05 = 88.5，無條件進位
            FormulaValue("feeLines#2", "89"),
            FormulaValue("feeLines#3", "20"),
        )
        assertEquals(FormulaResult.Evaluated(expected), result)
    }

    /** 驗證金額讀不懂時回傳指出訂單與欄位的失敗 */
    @Test
    fun evaluateOrder_金額讀不懂_回傳失敗並指出訂單與欄位() {
        // Given
        val order = makeOrder("A1", chargedAmount = "abc", itemCost = "600")

        // When
        val result = reconciliation.evaluateOrder(order)

        // Then
        val failure = LedgerFailure(
            LedgerFailureKind.DATA_CORRUPTION,
            entity = "LedgerOrder",
            reference = "A1",
            field = "chargedAmount",
            diagnosticCode = "dataCorruption",
        )
        assertEquals(FormulaResult.Failed(failure), result)
    }

    /**
     * 沒有運費、折抵與費用的已確認訂單
     *
     * @param id 訂單編號
     * @param chargedAmount 向客戶收取的金額
     * @param itemCost 商品成本
     * @return 以 [makeRawOrder] 為基礎，換成指定的編號、金額與成本的訂單
     */
    private fun makeOrder(id: String, chargedAmount: String, itemCost: String): RawOrder =
        makeRawOrder(id).copy(chargedAmount = chargedAmount, itemCost = itemCost, feeEntries = emptyList())
}
