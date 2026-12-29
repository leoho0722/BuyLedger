package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.coremodel.LedgerDecimal

/**
 * 以這份匯率把 [currency] 的金額換算成新台幣
 *
 * 幣別是新台幣時原樣回傳；其他幣別要匯率的基準是新台幣或 [currency] 才換算得出來，不做交叉換算
 *
 * 只除或乘一次：先算匯率的倒數再相乘，剛好是整數的金額會略小
 *
 * 換算的位數只在這裡處理：商與乘積往零捨去到有效數字 38 位、小數 128 位，
 * 見 [LedgerDecimal.truncatedToCanonicalDigits]；[LedgerDecimal.quotient] 的 50 位只是中間值
 *
 * @param amount 以 [currency] 計的金額
 * @param currency 金額的幣別
 * @return 新台幣金額；沒有可用的匯率，或換算結果的整數部分超過 38 位時為 `null`
 */
public fun FxRateSnapshot.twdAmount(amount: BigDecimal, currency: CurrencyCode): BigDecimal? {
    val rate = rates[currency]
    val twdRate = rates[CurrencyCode.TWD]
    return when {
        currency == CurrencyCode.TWD -> amount

        base == CurrencyCode.TWD && rate != null && rate > BigDecimal.ZERO ->
            LedgerDecimal.truncatedToCanonicalDigits(LedgerDecimal.quotient(amount, rate))

        base == currency && twdRate != null -> LedgerDecimal.truncatedToCanonicalDigits(amount * twdRate)

        else -> null
    }
}

/**
 * 查詢 [currency] 對新台幣的匯率
 *
 * 只用於顯示與判斷匯率是否可用，換算金額用 [twdAmount]
 *
 * @param currency 要查的幣別
 * @return 1 單位換得的新台幣；沒有可用的匯率時為 `null`
 */
public fun FxRateSnapshot.twdRate(currency: CurrencyCode): BigDecimal? = twdAmount(BigDecimal.ONE, currency)
