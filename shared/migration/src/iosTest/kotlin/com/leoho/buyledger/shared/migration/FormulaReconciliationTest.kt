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

    /** 2026-01-15 12:00 (台北) */
    private val january = 1_768_449_600_000

    /** 2026-02-01 01:00 (台北)，UTC 仍在一月 */
    private val februaryInTaipei = 1_769_878_800_000

    /** 2026-02-15 12:00 (台北) */
    private val february = 1_771_128_000_000

    /** 驗證含比例與固定費用的外幣訂單會算出每一項結果，費用依訂單上的順序排在最後 */
    @Test
    fun evaluateOrder_外幣訂單含比例與固定費用_回傳每一項結果() {
        // Given
        val order = makeOrder("A1", january, chargedAmount = "1770", itemCost = "1000").copy(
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

    /** 驗證每個基準時間所在的月份各自合計，結果的順序與基準時間相同 */
    @Test
    fun evaluateMonths_兩個月份的訂單_依基準時間的順序各自合計() {
        // Given
        val orders = listOf(
            makeOrder("A1", january, chargedAmount = "1000", itemCost = "600"),
            makeOrder("A2", februaryInTaipei, chargedAmount = "300", itemCost = "100"),
            makeOrder("A3", february, chargedAmount = "500", itemCost = "200"),
        )

        // When
        val result = reconciliation.evaluateMonths(orders, listOf(february, january), "Asia/Taipei", 2)

        // Then
        val expected = listOf(
            FormulaMonth(
                february,
                listOf(
                    FormulaValue("revenue", "800"),
                    FormulaValue("cost", "300"),
                    FormulaValue("profit", "500"),
                    FormulaValue("margin", "0.625"),
                ),
            ),
            FormulaMonth(
                january,
                listOf(
                    FormulaValue("revenue", "1000"),
                    FormulaValue("cost", "600"),
                    FormulaValue("profit", "400"),
                    FormulaValue("margin", "0.4"),
                ),
            ),
        )
        assertEquals(MonthlyFormulaResult.Evaluated(expected), result)
    }

    /** 驗證金額讀不懂時，單一訂單與各月份的計算都回傳指出訂單與欄位的失敗 */
    @Test
    fun evaluate_金額讀不懂_回傳失敗並指出訂單與欄位() {
        // Given
        val order = makeOrder("A1", january, chargedAmount = "abc", itemCost = "600")

        // When
        val orderResult = reconciliation.evaluateOrder(order)
        val monthlyResult = reconciliation.evaluateMonths(listOf(order), listOf(january), "Asia/Taipei", 2)

        // Then
        val failure = LedgerFailure(
            LedgerFailureKind.DATA_CORRUPTION,
            entity = "LedgerOrder",
            reference = "A1",
            field = "chargedAmount",
            diagnosticCode = "dataCorruption",
        )
        assertEquals(FormulaResult.Failed(failure), orderResult)
        assertEquals(MonthlyFormulaResult.Failed(failure), monthlyResult)
    }

    /** 驗證時區不存在或一週起始日不在 1 到 7 時，回傳指出參數名稱的失敗 */
    @Test
    fun evaluateMonths_時區不存在或一週起始日超出範圍_回傳失敗並指出參數() {
        val cases = listOf(
            Triple("Mars/Olympus", 2, "timeZoneIdentifier"),
            Triple("Asia/Taipei", 0, "firstWeekday"),
            Triple("Asia/Taipei", 8, "firstWeekday"),
        )
        for ((timeZone, firstWeekday, field) in cases) {
            // When
            val result = reconciliation.evaluateMonths(emptyList(), listOf(january), timeZone, firstWeekday)

            // Then
            val failure = LedgerFailure(
                LedgerFailureKind.DATA_CORRUPTION,
                entity = "",
                reference = "",
                field = field,
                diagnosticCode = "dataCorruption",
            )
            assertEquals(MonthlyFormulaResult.Failed(failure), result, "$timeZone $firstWeekday")
        }
    }

    /**
     * 沒有運費、折抵與費用的已確認訂單
     *
     * @param id 訂單編號
     * @param dateEpochMillis 訂單日期，epoch 毫秒
     * @param chargedAmount 向客戶收取的金額
     * @param itemCost 商品成本
     * @return 以 [makeRawOrder] 為基礎，換成指定的編號、日期、金額與成本的訂單
     */
    private fun makeOrder(id: String, dateEpochMillis: Long, chargedAmount: String, itemCost: String): RawOrder =
        makeRawOrder(id).copy(
            dateEpochMillis = dateEpochMillis,
            chargedAmount = chargedAmount,
            itemCost = itemCost,
            feeEntries = emptyList(),
        )
}
