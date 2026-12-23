package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import kotlin.test.Test
import kotlin.test.assertEquals

/** 費用金額的單元測試；其他規則由 `fee-entry-editing` 對照檔驗證 */
class OrderFeeEntryFormulasTest {

    /** 驗證 200 ÷ 3 的 1.5% 是 1 元，不因為商被截斷而少 1 元或多 1 元 */
    @Test
    fun amount_基準除不盡而費用是整數_三種取整方式都是同一個整數() {
        // Given
        val bases = FeeBaseAmounts(
            foreignCardPayment = LedgerDecimal.quotient(decimal("200"), decimal("3")),
            chargedAmount = BigDecimal.ZERO,
        )
        val roundings = listOf(FeeRounding.ROUND_UP, FeeRounding.ROUND_HALF_UP, FeeRounding.ROUND_DOWN)

        // When
        val amounts = roundings.map { rounding ->
            makeRateFee(value = decimal("0.015"), rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT, rounding = rounding)
                .amount(bases)
        }

        // Then
        assertEquals(List(3) { BigDecimal.ONE }, amounts)
    }
}
