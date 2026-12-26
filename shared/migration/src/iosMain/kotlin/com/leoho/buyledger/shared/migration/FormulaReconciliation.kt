package com.leoho.buyledger.shared.migration

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.LedgerFailure
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.toLedgerFailure
import com.leoho.buyledger.shared.data.toLedgerOrder
import com.leoho.buyledger.shared.domain.OrderSummary
import com.leoho.buyledger.shared.domain.summary

/**
 * 只給診斷使用：以共用模組的公式計算平台交來的資料，結果都是字串
 *
 * 純計算，在呼叫端的執行緒執行
 */
public class FormulaReconciliation internal constructor() {

    /**
     * 一筆訂單的每一項財務結果
     *
     * 項目名稱是 `OrderSummary` 的屬性名稱；各筆費用依訂單上的順序寫成 `feeLines#<位置>` (從 1 開始)，不含費用名稱
     *
     * 丟出的例外都轉成失敗結果，沒有接住的例外到 Swift 會讓 App 終止
     *
     * @param order 平台交來的訂單
     * @return 各項結果；訂單的值讀不懂或計算時丟出例外時是 [FormulaResult.Failed]
     */
    public fun evaluateOrder(order: RawOrder): FormulaResult = try {
        FormulaResult.Evaluated(order.requireLedgerOrder().summary.formulaValues())
    } catch (error: FormulaInputException) {
        FormulaResult.Failed(error.failure.toLedgerFailure())
    } catch (error: Exception) {
        FormulaResult.Failed(PersistenceFailure.FetchFailed(error).toLedgerFailure())
    }
}

/**
 * 建立 [FormulaReconciliation]
 *
 * @return 新的 [FormulaReconciliation]
 */
public fun makeFormulaReconciliation(): FormulaReconciliation = FormulaReconciliation()

/** 一筆訂單的對照結果 */
public sealed interface FormulaResult {

    /**
     * 算出的結果
     *
     * @property values 每一項結果
     */
    public data class Evaluated(val values: List<FormulaValue>) : FormulaResult

    /**
     * 無法計算
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : FormulaResult
}

/**
 * 一項公式結果
 *
 * @property name 結果在共用模組的屬性名稱
 * @property value 正規化十進位字串
 */
public data class FormulaValue(val name: String, val value: String)

/**
 * 交來的資料無法計算
 *
 * @property failure 無法計算的原因
 */
private class FormulaInputException(val failure: PersistenceFailure) : Exception()

/**
 * 把平台交來的訂單轉成帳本的訂單
 *
 * @return 轉換後的訂單
 * @throws FormulaInputException 轉換失敗時，例如有欄位的值讀不懂
 */
private fun RawOrder.requireLedgerOrder(): LedgerOrder = when (val result = toLedgerOrder()) {
    is PersistenceResult.Success -> result.value
    is PersistenceResult.Failure -> throw FormulaInputException(result.failure)
}

/**
 * 把訂單摘要的各項財務結果與各筆費用轉成公式結果
 *
 * @return 先是摘要的各項結果，接著依序是各筆費用的 `feeLines#<位置>`
 */
private fun OrderSummary.formulaValues(): List<FormulaValue> {
    val amounts = listOf(
        "revenue" to revenue,
        "itemCost" to itemCost,
        "domesticShipping" to domesticShipping,
        "internationalShipping" to internationalShipping,
        "foreignDomesticShipping" to foreignDomesticShipping,
        "shippingCost" to shippingCost,
        "fees" to fees,
        "totalCost" to totalCost,
        "profit" to profit,
        "margin" to margin,
    )
    val feeAmounts = feeLines.mapIndexed { index, line -> "feeLines#${index + 1}" to line.amount }
    return (amounts + feeAmounts).toFormulaValues()
}

/**
 * 把名稱與數值的組合轉成公式結果，數值的寫法和對照檔相同
 *
 * @return 公式結果，順序不變
 */
private fun List<Pair<String, BigDecimal>>.toFormulaValues(): List<FormulaValue> =
    map { (name, amount) -> FormulaValue(name, CanonicalDecimal.format(amount)) }
