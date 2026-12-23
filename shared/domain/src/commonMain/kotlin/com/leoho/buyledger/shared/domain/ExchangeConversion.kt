package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.coremodel.LedgerDecimal

/**
 * [amount] 元的 [currency] 是多少新台幣；沒有可用的匯率時為 `null`
 *
 * 只除或乘一次：先算匯率的倒數再相乘，剛好是整數的金額會略小。
 * 除不盡時有 50 位有效數字，見 [LedgerDecimal.quotient]
 */
public fun FxRateSnapshot.twdAmount(amount: BigDecimal, currency: CurrencyCode): BigDecimal? {
    val rate = rates[currency]
    val twdRate = rates[CurrencyCode.TWD]
    return when {
        currency == CurrencyCode.TWD -> amount
        base == CurrencyCode.TWD && rate != null && rate > BigDecimal.ZERO -> LedgerDecimal.quotient(amount, rate)
        base == currency && twdRate != null -> amount * twdRate
        else -> null
    }
}

/** 1 單位的 [currency] 是多少新台幣；只用於顯示與判斷匯率是否可用，換算金額用 [twdAmount] */
public fun FxRateSnapshot.twdRate(currency: CurrencyCode): BigDecimal? = twdAmount(BigDecimal.ONE, currency)
