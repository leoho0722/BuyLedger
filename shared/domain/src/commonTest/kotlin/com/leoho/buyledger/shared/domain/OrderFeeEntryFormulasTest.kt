package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import kotlin.test.Test
import kotlin.test.assertEquals

/** 費用金額與數值欄的單元測試；其他規則由 `fee-entry-editing` 對照檔驗證 */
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

    /** 驗證數值欄的數值：比例費用是百分比，固定金額是金額本身 */
    @Test
    fun inputValue_比例與固定金額_百分比與金額本身() {
        // Given
        val rateFee = makeRateFee(value = decimal("0.05"))
        val fixedFee = makeRateFee(value = decimal("30.5")).copy(calculation = FeeCalculation.FIXED_AMOUNT)

        // When
        val inputValues = listOf(rateFee.inputValue, fixedFee.inputValue)

        // Then
        assertEquals(listOf(decimal("5"), decimal("30.5")), inputValues)
        assertEquals(decimal("5"), rateFee.ratePercentage)
    }

    /** 驗證百分比的第三位小數是 5 時遠離零捨入，固定金額不捨入 */
    @Test
    fun replacingInputValue_第三位小數是五_比例遠離零捨入而固定金額原樣() {
        // Given
        val rateFee = makeRateFee(value = BigDecimal.ZERO)
        val fixedFee = rateFee.copy(calculation = FeeCalculation.FIXED_AMOUNT)
        val inputs = listOf("4.555", "-4.555").map(::decimal)

        // When
        val rates = inputs.map { CanonicalDecimal.format(rateFee.replacingInputValue(it).value) }
        val amounts = inputs.map { CanonicalDecimal.format(fixedFee.replacingInputValue(it).value) }

        // Then
        assertEquals(listOf("0.0456", "-0.0456"), rates)
        assertEquals(listOf("4.555", "-4.555"), amounts)
    }

    /** 驗證讀出的百分比原樣寫回時費用不變 */
    @Test
    fun replacingInputValue_寫回讀出的數值_費用不變() {
        // Given
        val fees = listOf("0", "0.0367", "0.0456", "1").map { makeRateFee(value = decimal(it)) }

        // When
        val rewritten = fees.map { it.replacingInputValue(it.inputValue) }

        // Then
        assertEquals(fees, rewritten)
    }

    /** 驗證超過有效範圍的輸入原樣換上，夾限由 `clampedToValidRange` 處理 */
    @Test
    fun replacingInputValue_超過有效範圍_不夾限() {
        // Given
        val rateFee = makeRateFee(value = BigDecimal.ZERO)
        val fixedFee = rateFee.copy(calculation = FeeCalculation.FIXED_AMOUNT)

        // When
        val replaced = listOf(
            rateFee.replacingInputValue(decimal("150")),
            rateFee.replacingInputValue(decimal("-4")),
            fixedFee.replacingInputValue(decimal("-10")),
        )
        val clamped = replaced.map { it.clampedToValidRange() }

        // Then
        assertEquals(listOf("1.5", "-0.04", "-10"), replaced.map { CanonicalDecimal.format(it.value) })
        assertEquals(listOf("1", "0", "0"), clamped.map { CanonicalDecimal.format(it.value) })
    }
}
