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
     *
     * @param order 平台交來的訂單
     * @return 各項結果；訂單的值讀不懂或計算時丟出例外時是 [FormulaResult.Failed]
     */
    public fun evaluateOrder(order: RawOrder): FormulaResult = computing(FormulaResult::Failed) {
        FormulaResult.Evaluated(order.requireLedgerOrder().summary.formulaValues())
    }

    /**
     * 以每個時間所在的月份為基準，計算總覽統計的營業額、成本、獲利與毛利率
     *
     * @param orders 平台交來的訂單；只有計入營收的訂單列入合計
     * @param referenceEpochMillis 指定月份的基準時間 (epoch 毫秒)
     * @param timeZoneIdentifier 劃分月份的時區，例如 `Asia/Taipei`
     * @param firstWeekday 一週的第一天，1 是週日，7 是週六
     * @return 每個基準時間的合計，順序和 [referenceEpochMillis] 相同；任一筆訂單讀不懂、時區或一週起始日不能用，
     *     或計算時丟出例外時是 [MonthlyFormulaResult.Failed]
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

/**
 * 交來的資料無法計算
 *
 * @property failure 無法計算的原因
 */
private class FormulaInputException(val failure: PersistenceFailure) : Exception()

/**
 * 執行 [compute]，丟出的例外轉成失敗結果
 *
 * 沒有接住的例外到 Swift 會讓 App 終止
 *
 * @param T 結果的型別
 * @param makeFailed 以失敗原因建立失敗結果
 * @param compute 要執行的計算
 * @return [compute] 的結果；丟出例外時是 [makeFailed] 的結果
 */
private inline fun <T> computing(makeFailed: (LedgerFailure) -> T, compute: () -> T): T = try {
    compute()
} catch (error: FormulaInputException) {
    makeFailed(error.failure.toLedgerFailure())
} catch (error: Exception) {
    makeFailed(PersistenceFailure.FetchFailed(error).toLedgerFailure())
}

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
 * 以平台交來的時區與一週起始日建立計算用的日曆
 *
 * `LedgerCalendar` 不檢查一週起始日，超出範圍時在這裡擋下
 *
 * @param timeZoneIdentifier 時區識別碼，例如 `Asia/Taipei`
 * @param firstWeekday 一週的第一天，1 是週日，7 是週六
 * @return 建立的日曆
 * @throws FormulaInputException [firstWeekday] 不在 1 到 7，或 [timeZoneIdentifier] 不是認得的時區時
 */
private fun makeCalendar(timeZoneIdentifier: String, firstWeekday: Int): LedgerCalendar {
    if (firstWeekday !in 1..7) throw unreadableArgument("firstWeekday")
    val timeZone = try {
        TimeZoneContext.System.get(timeZoneIdentifier)
    } catch (_: IllegalArgumentException) {
        throw unreadableArgument("timeZoneIdentifier")
    }
    return LedgerCalendar(timeZone, firstWeekday)
}

/**
 * 建立參數不能使用時的例外
 *
 * @param name 參數名稱，寫在失敗原因的欄位
 * @return 原因是 [PersistenceFailure.DataCorruption] 的例外，由呼叫端丟出
 */
private fun unreadableArgument(name: String) =
    FormulaInputException(PersistenceFailure.DataCorruption(entity = "", identifier = "", field = name))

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
