package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 報價換算順序的單元測試；其他規則由 `quote-pricing` 對照檔驗證 */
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
}
