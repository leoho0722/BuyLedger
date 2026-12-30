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
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlin.time.Instant

// spectra-scenario: financial-formula-parity / An amount converted with an exchange rate
// spectra-scenario: financial-formula-parity / A quoted amount that is whole after the conversion
// spectra-scenario: financial-formula-parity / A quoted fee that is whole although the conversion does not terminate
/** 報價；以匯率換算出的金額，兩個平台都捨入到小數 4 位再比較 */
internal object QuotePricingParity :
    ParitySubject<QuotePricingParity.Input, QuotePricingParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 以 [QuotePricing.calculate] 重算報價
     *
     * @param input 案例的輸入
     * @return 報價的結果，各欄位見 [Expected]
     */
    override fun compute(input: Input): Expected {
        val pricing = QuotePricing.calculate(input.toQuoteInput())
        val costLines = pricing.estimatedSummary?.costLines(parityNameCollator())
        return Expected(
            availableShare = pricing.availableShare,
            breakdownItems = costLines?.map { ParityCostLine(CostLine(it.kind, roundedForComparison(it.amount))) },
            displayedSuggestedTwd = pricing.displayedSuggestedTwd,
            displayedTotalCostTwd = roundedForComparison(pricing.displayedTotalCostTwd),
            estimatedMarginPercent = pricing.estimatedMarginPercent,
            estimatedProfitTwd = pricing.estimatedProfitTwd?.let(::roundedForComparison),
            foreignDomesticTwd = roundedForComparison(pricing.foreignDomesticTwd),
            heroMessage = when (pricing.heroMessage) {
                is HeroMessage.Estimate -> "estimate"
                HeroMessage.MarginTooHigh -> "marginTooHigh"
                HeroMessage.NoEstimate -> "noEstimate"
                HeroMessage.RateUnavailable -> "rateUnavailable"
            },
            itemTwd = roundedForComparison(pricing.itemTwd),
            subtotalTwd = roundedForComparison(pricing.subtotalTwd),
            suggestedTwd = pricing.suggestedTwd,
        )
    }

    /**
     * 把金額捨入到小數 4 位，中點遠離零
     *
     * @param amount 要捨入的金額
     * @return 捨入後的金額
     */
    private fun roundedForComparison(amount: BigDecimal): BigDecimal =
        amount.scale(4, RoundingMode.ROUND_HALF_AWAY_FROM_ZERO)

    /**
     * 報價案例的輸入，欄位與 [QuoteInput] 對應
     *
     * @property domesticShippingTwd 國內運費，新台幣
     * @property feeEntries 費用清單
     * @property foreignDomesticShipping 來源國的當地運費，來源幣別
     * @property fromCurrency 來源幣別的代碼
     * @property internationalShippingTwd 國際運費，新台幣
     * @property itemPrice 商品金額，來源幣別
     * @property rateSnapshot 匯率；還沒取得時為 `null`
     * @property targetMarginPercent 目標毛利的百分比，30 是 30%
     */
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
        /**
         * 轉成 [QuoteInput]，幣別、匯率與費用清單也一併轉換
         *
         * @return 報價的輸入；沒有匯率時 `rateSnapshot` 為 `null`
         */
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

    /**
     * 匯率；時間不影響換算
     *
     * @property base 基準幣別的代碼
     * @property rates 1 單位基準幣別可換多少各幣別，鍵是幣別代碼
     */
    @Serializable
    class RateSnapshot(private val base: String, private val rates: Map<String, BigDecimal>) {
        /**
         * 轉成 [FxRateSnapshot]，日期固定為紀元起點
         *
         * @return 匯率快照，幣別代碼轉成 [CurrencyCode]，匯率的值不變
         */
        fun toFxRateSnapshot() = FxRateSnapshot(
            date = Instant.fromEpochMilliseconds(0),
            base = CurrencyCode(base),
            rates = rates.mapKeys { CurrencyCode(it.key) },
        )
    }

    /**
     * 報價計算的結果，金額欄位 (建議售價除外) 捨入到小數 4 位後才比對
     *
     * @property availableShare 售價中可以分給小計的比例，以小數表示
     * @property breakdownItems 成本明細，費用依名稱排序；沒有建議售價時為 `null`
     * @property displayedSuggestedTwd 畫面顯示的建議售價；沒有建議售價，或沒有可用的匯率時為 `null`
     * @property displayedTotalCostTwd 總成本；沒有建議售價時是小計
     * @property estimatedMarginPercent 預估毛利率的百分比，30 是 30%；沒有建議售價或售價為 0 時為 `null`
     * @property estimatedProfitTwd 預估獲利；沒有建議售價時為 `null`
     * @property foreignDomesticTwd 來源國的當地運費，新台幣
     * @property heroMessage 建議售價下方的訊息，以 `estimate`、`marginTooHigh`、`noEstimate`、`rateUnavailable` 表示
     * @property itemTwd 商品金額，新台幣
     * @property subtotalTwd 小計：商品、三種運費，以及不隨售價變動的費用
     * @property suggestedTwd 建議售價，無條件進位到 10 元；可分給小計的比例不是正數時為 `null`
     */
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
