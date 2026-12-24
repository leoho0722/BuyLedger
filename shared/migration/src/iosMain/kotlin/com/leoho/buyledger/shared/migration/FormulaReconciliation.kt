package com.leoho.buyledger.shared.migration

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.LedgerFailure
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.toLedgerFailure
import com.leoho.buyledger.shared.data.toLedgerOrder
import com.leoho.buyledger.shared.domain.DashboardStats
import com.leoho.buyledger.shared.domain.OrderSummary
import com.leoho.buyledger.shared.domain.summary
import kotlin.time.Instant
import kotlinx.datetime.TimeZoneContext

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
     */
    public fun evaluateOrder(order: RawOrder): FormulaResult = computing(FormulaResult::Failed) {
        FormulaResult.Evaluated(order.requireLedgerOrder().summary.formulaValues())
    }

    /**
     * 以每個時間所在的月份為基準，計算總覽統計的營業額、成本、獲利與毛利率；
     * 結果的順序和 [referenceEpochMillis] 相同
     *
     * @param timeZoneIdentifier 劃分月份的時區，例如 `Asia/Taipei`
     * @param firstWeekday 一週的第一天，1 是週日，7 是週六
     */
    public fun evaluateMonths(
        orders: List<RawOrder>,
        referenceEpochMillis: List<Long>,
        timeZoneIdentifier: String,
        firstWeekday: Int,
    ): MonthlyFormulaResult = computing(MonthlyFormulaResult::Failed) {
        val calendar = makeCalendar(timeZoneIdentifier, firstWeekday)
        val ledgerOrders = orders.map { it.requireLedgerOrder() }
        val months = referenceEpochMillis.map { reference ->
            val stats = DashboardStats.calculate(
                orders = ledgerOrders,
                monthlyGoal = BigDecimal.ZERO,
                now = Instant.fromEpochMilliseconds(reference),
                calendar = calendar,
            )
            val amounts = listOf(
                "revenue" to stats.revenue,
                "cost" to stats.cost,
                "profit" to stats.profit,
                "margin" to stats.margin,
            )
            FormulaMonth(reference, amounts.toFormulaValues())
        }
        MonthlyFormulaResult.Evaluated(months)
    }
}

/** 建立 [FormulaReconciliation] */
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

/** 各月份合計的對照結果 */
public sealed interface MonthlyFormulaResult {

    /**
     * 算出的結果
     *
     * @property months 每個基準時間的合計
     */
    public data class Evaluated(val months: List<FormulaMonth>) : MonthlyFormulaResult

    /**
     * 無法計算
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : MonthlyFormulaResult
}

/**
 * 一個月份的合計
 *
 * @property referenceEpochMillis 指定月份的基準時間
 * @property values 營業額、成本、獲利與毛利率
 */
public data class FormulaMonth(val referenceEpochMillis: Long, val values: List<FormulaValue>)

/** 交來的資料無法計算 */
private class FormulaInputException(val failure: PersistenceFailure) : Exception()

/** 執行 [compute]，丟出的例外轉成失敗結果；沒有接住的例外到 Swift 會讓 App 終止 */
private inline fun <T> computing(makeFailed: (LedgerFailure) -> T, compute: () -> T): T = try {
    compute()
} catch (error: FormulaInputException) {
    makeFailed(error.failure.toLedgerFailure())
} catch (error: Exception) {
    makeFailed(PersistenceFailure.FetchFailed(error).toLedgerFailure())
}

private fun RawOrder.requireLedgerOrder(): LedgerOrder = when (val result = toLedgerOrder()) {
    is PersistenceResult.Success -> result.value
    is PersistenceResult.Failure -> throw FormulaInputException(result.failure)
}

/** `LedgerCalendar` 不檢查一週起始日，超出範圍時在這裡擋下 */
private fun makeCalendar(timeZoneIdentifier: String, firstWeekday: Int): LedgerCalendar {
    if (firstWeekday !in 1..7) throw unreadableArgument("firstWeekday")
    val timeZone = try {
        TimeZoneContext.System.get(timeZoneIdentifier)
    } catch (_: IllegalArgumentException) {
        throw unreadableArgument("timeZoneIdentifier")
    }
    return LedgerCalendar(timeZone, firstWeekday)
}

private fun unreadableArgument(name: String) =
    FormulaInputException(PersistenceFailure.DataCorruption(entity = "", identifier = "", field = name))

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

/** 和對照檔的寫法相同 */
private fun List<Pair<String, BigDecimal>>.toFormulaValues(): List<FormulaValue> =
    map { (name, amount) -> FormulaValue(name, CanonicalDecimal.format(amount)) }
