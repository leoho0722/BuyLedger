package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry

/**
 * 報價的輸入；金額與目標毛利都不可小於 0，由呼叫端先限制
 *
 * @property fromCurrency 來源幣別
 * @property rateSnapshot 匯率；還沒取得時為 `null`
 * @property itemPrice 商品金額，來源幣別
 * @property foreignDomesticShipping 來源國的當地運費，來源幣別
 * @property domesticShippingTwd 國內運費，新台幣
 * @property internationalShippingTwd 國際運費，新台幣
 * @property targetMarginPercent 目標毛利的百分比，30 是 30%
 * @property feeEntries 費用清單
 */
public data class QuoteInput(
    val fromCurrency: CurrencyCode,
    val rateSnapshot: FxRateSnapshot?,
    val itemPrice: BigDecimal,
    val foreignDomesticShipping: BigDecimal,
    val domesticShippingTwd: BigDecimal,
    val internationalShippingTwd: BigDecimal,
    val targetMarginPercent: BigDecimal,
    val feeEntries: List<OrderFeeEntry>,
)

/**
 * 報價的結果，金額都是新台幣；沒有可用的匯率時，換算的金額當作 0
 *
 * @property hasUsableRate 是否有可用的匯率；來源幣別是新台幣時不需要匯率
 * @property itemTwd 商品金額
 * @property foreignDomesticTwd 來源國的當地運費
 * @property subtotalTwd 小計：商品、三種運費，以及不隨售價變動的費用
 * @property availableShare 售價中可以分給小計的比例：1 減去目標毛利，再減去以收款計算的費率
 * @property suggestedTwd 建議售價，無條件進位到 10 元；[availableShare] 不是正數時為 `null`
 * @property estimatedSummary 以建議售價收款時的成本與獲利；沒有建議售價時為 `null`
 */
public data class QuotePricing(
    val hasUsableRate: Boolean,
    val itemTwd: BigDecimal,
    val foreignDomesticTwd: BigDecimal,
    val subtotalTwd: BigDecimal,
    val availableShare: BigDecimal,
    val suggestedTwd: BigDecimal?,
    val estimatedSummary: OrderSummary?,
) {

    /** 畫面顯示的建議售價；沒有可用的匯率時也是 `null` */
    val displayedSuggestedTwd: BigDecimal?
        get() = if (hasUsableRate) suggestedTwd else null

    /** 預估獲利 */
    val estimatedProfitTwd: BigDecimal?
        get() = estimatedSummary?.profit

    /** 預估毛利率的百分比，30 是 30%；沒有建議售價或售價為 0 時為 `null` */
    val estimatedMarginPercent: BigDecimal?
        get() = estimatedSummary
            ?.takeUnless { it.revenue.isZero() }
            ?.let { LedgerDecimal.percentFromFraction(it.margin) }

    /** 成本拆解的總成本；沒有建議售價時是小計 */
    val displayedTotalCostTwd: BigDecimal
        get() = estimatedSummary?.totalCost ?: subtotalTwd

    /** 建議售價下方顯示的訊息 */
    val heroMessage: HeroMessage
        get() {
            val profit = estimatedProfitTwd
            val marginPercent = estimatedMarginPercent
            return when {
                !hasUsableRate -> HeroMessage.RateUnavailable
                suggestedTwd == null -> HeroMessage.MarginTooHigh
                profit == null || marginPercent == null -> HeroMessage.NoEstimate
                else -> HeroMessage.Estimate(profit, marginPercent)
            }
        }

    /**
     * 一項成本占 [displayedTotalCostTwd] 的比例，只用於成本拆解的長條
     *
     * 總成本不足 1 元時以 1 當分母
     *
     * @param amount 這一項成本的新台幣金額
     * @return 比例；[amount] 超過分母時大於 1
     */
    public fun costShare(amount: BigDecimal): Double =
        displayRatio(amount, maxOf(displayedTotalCostTwd, BigDecimal.ONE))

    /** 建議售價下方的訊息 */
    public sealed interface HeroMessage {

        /** 沒有可用的匯率 */
        public data object RateUnavailable : HeroMessage

        /** 目標毛利加上以收款計算的費率達到 100%，算不出售價 */
        public data object MarginTooHigh : HeroMessage

        /** 售價為 0，沒有可以顯示的預估 */
        public data object NoEstimate : HeroMessage

        /**
         * 預估的獲利與毛利率
         *
         * @property profitTwd 預估獲利
         * @property marginPercent 預估毛利率的百分比
         */
        public data class Estimate(val profitTwd: BigDecimal, val marginPercent: BigDecimal) : HeroMessage
    }

    /** 報價的計算 */
    public companion object {

        /**
         * 計算報價
         *
         * @param input 報價的輸入
         * @return 建議售價與成本拆解；可分給小計的比例不是正數時沒有建議售價與預估
         */
        public fun calculate(input: QuoteInput): QuotePricing {
            // 先相加再換算：分開換算會各截斷一次，剛好是整數的合計會略小，捨去尾數的費用因此少 1 元
            val foreignCardPayment = input.twdAmount(input.itemPrice + input.foreignDomesticShipping)
            val chargedAmountRates = input.feeEntries.filter { it.isChargedAmountRate }
            val otherFees = input.feeEntries.filterNot { it.isChargedAmountRate }
            // 其他費用都不使用收款金額
            val otherFeeBases = FeeBaseAmounts(foreignCardPayment, chargedAmount = BigDecimal.ZERO)

            val subtotal = foreignCardPayment +
                input.domesticShippingTwd +
                input.internationalShippingTwd +
                otherFees.total { it.amount(otherFeeBases) }
            val availableShare = BigDecimal.ONE -
                LedgerDecimal.fractionFromPercent(input.targetMarginPercent) -
                chargedAmountRates.total(OrderFeeEntry::value)
            val suggested = if (availableShare > BigDecimal.ZERO) {
                LedgerDecimal.roundedUpToTens(LedgerDecimal.quotient(subtotal, availableShare))
            } else {
                null
            }

            val item = input.twdAmount(input.itemPrice)
            val foreignDomestic = input.twdAmount(input.foreignDomesticShipping)
            return QuotePricing(
                hasUsableRate = input.hasUsableRate,
                itemTwd = item,
                foreignDomesticTwd = foreignDomestic,
                subtotalTwd = subtotal,
                availableShare = availableShare,
                suggestedTwd = suggested,
                estimatedSummary = suggested?.let {
                    OrderSummary(
                        revenue = it,
                        itemCost = item,
                        domesticShipping = input.domesticShippingTwd,
                        internationalShipping = input.internationalShippingTwd,
                        foreignDomesticShipping = foreignDomestic,
                        feeLines = input.feeEntries.feeLines(FeeBaseAmounts(foreignCardPayment, chargedAmount = it)),
                    )
                },
            )
        }

        /** 是否隨售價變動 */
        private val OrderFeeEntry.isChargedAmountRate: Boolean
            get() = calculation == FeeCalculation.RATE && rateBase == FeeRateBase.CHARGED_AMOUNT

        /** 能不能換算成新台幣：來源幣別是新台幣，或 [QuoteInput.rateSnapshot] 算得出大於 0 的匯率 */
        private val QuoteInput.hasUsableRate: Boolean
            get() {
                if (fromCurrency == CurrencyCode.TWD) return true
                val rate = rateSnapshot?.twdRate(fromCurrency) ?: return false
                return rate > BigDecimal.ZERO
            }

        /**
         * 把來源幣別的金額換算成新台幣
         *
         * @param amount 來源幣別的金額
         * @return 新台幣金額；沒有匯率可以換算時為 0
         */
        private fun QuoteInput.twdAmount(amount: BigDecimal): BigDecimal {
            if (fromCurrency == CurrencyCode.TWD) return amount
            return rateSnapshot?.twdAmount(amount, fromCurrency) ?: BigDecimal.ZERO
        }
    }
}
