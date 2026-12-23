@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.RoundingMode
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.domain.OrderSummary.CostLine
import com.leoho.buyledger.shared.domain.QuoteInput
import com.leoho.buyledger.shared.domain.QuotePricing
import com.leoho.buyledger.shared.domain.QuotePricing.HeroMessage
import kotlin.time.Instant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / A quoted amount that is whole after the conversion
// spectra-scenario: financial-formula-parity / A quoted fee that is whole although the conversion does not terminate
/** 報價；以匯率換算出的金額，兩個平台都捨入到小數 4 位再比較 */
internal object QuotePricingParity :
    ParitySubject<QuotePricingParity.Input, QuotePricingParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val pricing = QuotePricing.calculate(input.toQuoteInput())
        val costLines = pricing.estimatedSummary?.costLines(parityNameCollator())
        return Expected(
            availableShare = pricing.availableShare,
            breakdownItems = costLines?.map { ParityCostLine(CostLine(it.kind, converted(it.amount))) },
            displayedSuggestedTwd = pricing.displayedSuggestedTwd,
            displayedTotalCostTwd = converted(pricing.displayedTotalCostTwd),
            estimatedMarginPercent = pricing.estimatedMarginPercent,
            estimatedProfitTwd = pricing.estimatedProfitTwd?.let(::converted),
            foreignDomesticTwd = converted(pricing.foreignDomesticTwd),
            heroMessage = when (pricing.heroMessage) {
                is HeroMessage.Estimate -> "estimate"
                HeroMessage.MarginTooHigh -> "marginTooHigh"
                HeroMessage.NoEstimate -> "noEstimate"
                HeroMessage.RateUnavailable -> "rateUnavailable"
            },
            itemTwd = converted(pricing.itemTwd),
            subtotalTwd = converted(pricing.subtotalTwd),
            suggestedTwd = pricing.suggestedTwd,
        )
    }

    private fun converted(amount: BigDecimal): BigDecimal =
        amount.scale(4, RoundingMode.ROUND_HALF_AWAY_FROM_ZERO)

    @Serializable
    class Input(
        @SerialName("domesticShippingTWD") private val domesticShippingTwd: BigDecimal,
        private val feeEntries: List<ParityFeeEntry>,
        private val foreignDomesticShipping: BigDecimal,
        private val fromCurrency: String,
        @SerialName("internationalShippingTWD") private val internationalShippingTwd: BigDecimal,
        private val itemPrice: BigDecimal,
        private val rateSnapshot: RateSnapshot?,
        private val targetMarginPercent: BigDecimal,
    ) {
        fun toQuoteInput() = QuoteInput(
            fromCurrency = CurrencyCode(fromCurrency),
            rateSnapshot = rateSnapshot?.toFxRateSnapshot(),
            itemPrice = itemPrice,
            foreignDomesticShipping = foreignDomesticShipping,
            domesticShippingTwd = domesticShippingTwd,
            internationalShippingTwd = internationalShippingTwd,
            targetMarginPercent = targetMarginPercent,
            feeEntries = feeEntries.map(ParityFeeEntry::toOrderFeeEntry),
        )
    }

    /** 匯率；時間不影響換算 */
    @Serializable
    class RateSnapshot(private val base: String, private val rates: Map<String, BigDecimal>) {
        fun toFxRateSnapshot() = FxRateSnapshot(
            date = Instant.fromEpochMilliseconds(0),
            base = CurrencyCode(base),
            rates = rates.mapKeys { CurrencyCode(it.key) },
        )
    }

    @Serializable
    class Expected(
        private val availableShare: BigDecimal,
        private val breakdownItems: List<ParityCostLine>?,
        @SerialName("displayedSuggestedTWD") private val displayedSuggestedTwd: BigDecimal?,
        @SerialName("displayedTotalCostTWD") private val displayedTotalCostTwd: BigDecimal,
        private val estimatedMarginPercent: BigDecimal?,
        @SerialName("estimatedProfitTWD") private val estimatedProfitTwd: BigDecimal?,
        @SerialName("foreignDomesticTWD") private val foreignDomesticTwd: BigDecimal,
        private val heroMessage: String,
        @SerialName("itemTWD") private val itemTwd: BigDecimal,
        @SerialName("subtotalTWD") private val subtotalTwd: BigDecimal,
        @SerialName("suggestedTWD") private val suggestedTwd: BigDecimal?,
    )
}
