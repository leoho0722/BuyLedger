package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import com.leoho.buyledger.shared.coremodel.nameKey

/** 加總每個項目的金額 */
internal inline fun <T> Iterable<T>.total(amount: (T) -> BigDecimal): BigDecimal =
    fold(BigDecimal.ZERO) { total, item -> total + amount(item) }

/** 獲利占收款的比例；沒有收款時為 0 */
internal fun margin(profit: BigDecimal, revenue: BigDecimal): BigDecimal =
    if (revenue.isZero()) BigDecimal.ZERO else LedgerDecimal.ratio(profit, revenue)

/** 相對 [previous] 的成長率，[previous] 是負數時以絕對值為分母；[previous] 為 0 時是 `null` */
internal fun growth(current: BigDecimal, previous: BigDecimal): BigDecimal? =
    if (previous.isZero()) null else LedgerDecimal.ratio(current - previous, previous.abs())

/** [part] 占 [whole] 的比例，只用於進度條長度；[whole] 為 0 時是 0 */
internal fun displayRatio(part: BigDecimal, whole: BigDecimal): Double =
    if (whole.isZero()) 0.0 else LedgerDecimal.quotient(part, whole).toDisplayDouble()

/** 相對於第一名的比例，限制在 0 到 1；第一名不是正數時為 0 */
internal fun displayRatioToTop(amount: BigDecimal, top: BigDecimal): Double =
    if (top > BigDecimal.ZERO) displayRatio(amount, top).coerceIn(0.0, 1.0) else 0.0

/** 轉成畫圖用的浮點數，不用於金額計算 */
internal fun BigDecimal.toDisplayDouble(): Double = doubleValue(exactRequired = false)

/**
 * 某個名稱的合計金額
 *
 * @property name 名稱，採用第一次出現的寫法
 * @property amount 合計金額
 */
internal data class NamedAmount(val name: String, val amount: BigDecimal)

/** 依名稱加總，依第一次出現的順序排列 */
internal fun List<NamedAmount>.totalByName(): List<NamedAmount> =
    groupBy { nameKey(it.name) }.values.map { sameName ->
        NamedAmount(sameName.first().name, sameName.total(NamedAmount::amount))
    }
