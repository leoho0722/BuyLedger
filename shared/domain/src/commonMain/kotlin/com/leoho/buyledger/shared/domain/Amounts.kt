package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import com.leoho.buyledger.shared.coremodel.nameKey

/**
 * 加總每個項目的金額
 *
 * @param T 項目的型別
 * @param amount 取出一個項目的金額
 * @return 合計金額；沒有項目時為 0
 */
internal inline fun <T> Iterable<T>.total(amount: (T) -> BigDecimal): BigDecimal =
    fold(BigDecimal.ZERO) { total, item -> total + amount(item) }

/**
 * 獲利占收款的比例
 *
 * @param profit 獲利
 * @param revenue 收款
 * @return 比例，捨入到小數 10 位；沒有收款時為 0
 */
internal fun margin(profit: BigDecimal, revenue: BigDecimal): BigDecimal =
    if (revenue.isZero()) BigDecimal.ZERO else LedgerDecimal.ratio(profit, revenue)

/**
 * [current] 相對 [previous] 的成長率
 *
 * [previous] 是負數時以絕對值為分母
 *
 * @param current 本期的金額
 * @param previous 上期的金額
 * @return 成長率，捨入到小數 10 位；[previous] 為 0 時是 `null`
 */
internal fun growth(current: BigDecimal, previous: BigDecimal): BigDecimal? =
    if (previous.isZero()) null else LedgerDecimal.ratio(current - previous, previous.abs())

/**
 * [part] 占 [whole] 的比例，只用於進度條長度
 *
 * @param part 部分的金額
 * @param whole 全體的金額
 * @return 比例，不限制在 0 到 1；[whole] 為 0 時是 0
 */
internal fun displayRatio(part: BigDecimal, whole: BigDecimal): Double =
    if (whole.isZero()) 0.0 else LedgerDecimal.quotient(part, whole).toDisplayDouble()

/**
 * [amount] 相對於第一名的比例，只用於排行的進度條長度
 *
 * @param amount 這一列的金額
 * @param top 第一名的金額
 * @return 限制在 0 到 1 的比例；[top] 不是正數時為 0
 */
internal fun displayRatioToTop(amount: BigDecimal, top: BigDecimal): Double =
    if (top > BigDecimal.ZERO) displayRatio(amount, top).coerceIn(0.0, 1.0) else 0.0

/**
 * 把數值轉成畫圖用的浮點數，不用於金額計算
 *
 * @return 浮點數，可能失去精度
 */
internal fun BigDecimal.toDisplayDouble(): Double = doubleValue(exactRequired = false)

/**
 * 某個名稱的合計金額
 *
 * @property name 名稱，採用第一次出現的寫法
 * @property amount 合計金額
 */
internal data class NamedAmount(val name: String, val amount: BigDecimal)

/**
 * 依名稱加總清單裡的金額，名稱是否相同以 [nameKey] 判斷
 *
 * @return 每個名稱一筆，名稱採用第一次出現的寫法，依第一次出現的順序排列
 */
internal fun List<NamedAmount>.totalByName(): List<NamedAmount> =
    groupBy { nameKey(it.name) }.values.map { sameName ->
        NamedAmount(sameName.first().name, sameName.total(NamedAmount::amount))
    }
