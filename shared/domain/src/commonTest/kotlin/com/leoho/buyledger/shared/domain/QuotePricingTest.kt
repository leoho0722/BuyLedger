package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 報價換算順序與成本比例的單元測試；其他規則由 `quote-pricing` 對照檔驗證 */
class QuotePricingTest {

    /** 驗證商品 474 與運費 1 日圓以 4.75 換算，小計剛好是 100 元；分開換算會得到 99.99… */
    @Test
    fun calculate_商品與當地運費合計才除得盡_小計是精確的整數() {
        // Given
        val jpy = CurrencyCode("JPY")
        val input = QuoteInput(
            fromCurrency = jpy,
            rateSnapshot = FxRateSnapshot(
                date = Instant.fromEpochMilliseconds(0),
                base = CurrencyCode.TWD,
                rates = mapOf(jpy to decimal("4.75")),
            ),
            itemPrice = decimal("474"),
            foreignDomesticShipping = BigDecimal.ONE,
            domesticShippingTwd = BigDecimal.ZERO,
            internationalShippingTwd = BigDecimal.ZERO,
            targetMarginPercent = BigDecimal.ZERO,
            feeEntries = emptyList(),
        )

        // When
        val pricing = QuotePricing.calculate(input)

        // Then
        assertEquals(decimal("100"), pricing.subtotalTwd)
    }

    /** 驗證總成本不足 1 元時以 1 當分母 */
    @Test
    fun costShare_總成本不足一元_以一當分母() {
        // Given
        val halfDollar = makeTwdPricing(itemPrice = decimal("0.5"))
        val free = makeTwdPricing(itemPrice = BigDecimal.ZERO)

        // When
        val shares = listOf(
            halfDollar.costShare(decimal("0.5")),
            free.costShare(BigDecimal.ZERO),
            free.costShare(decimal("0.25")),
        )

        // Then
        assertEquals(decimal("0.5"), halfDollar.displayedTotalCostTwd)
        assertEquals(BigDecimal.ZERO, free.displayedTotalCostTwd)
        assertEquals(listOf(0.5, 0.0, 0.25), shares)
    }

    /** 驗證總成本超過 1 元時是金額占總成本的比例 */
    @Test
    fun costShare_總成本超過一元_占總成本的比例() {
        // Given
        val pricing = makeTwdPricing(itemPrice = decimal("150"), domesticShippingTwd = decimal("50"))

        // When
        val share = pricing.costShare(decimal("50"))

        // Then
        assertEquals(0.25, share)
    }

    /**
     * 只有商品與國內運費、目標毛利是 0 的新台幣報價
     *
     * @param itemPrice 商品金額
     * @param domesticShippingTwd 國內運費
     * @return 算出的報價
     */
    private fun makeTwdPricing(itemPrice: BigDecimal, domesticShippingTwd: BigDecimal = BigDecimal.ZERO) =
        QuotePricing.calculate(
            QuoteInput(
                fromCurrency = CurrencyCode.TWD,
                rateSnapshot = null,
                itemPrice = itemPrice,
                foreignDomesticShipping = BigDecimal.ZERO,
                domesticShippingTwd = domesticShippingTwd,
                internationalShippingTwd = BigDecimal.ZERO,
                targetMarginPercent = BigDecimal.ZERO,
                feeEntries = emptyList(),
            ),
        )
}
