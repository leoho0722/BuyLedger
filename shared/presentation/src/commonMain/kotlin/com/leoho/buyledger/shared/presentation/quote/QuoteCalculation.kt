package com.leoho.buyledger.shared.presentation.quote

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.domain.OrderSummary
import com.leoho.buyledger.shared.domain.QuoteInput
import com.leoho.buyledger.shared.domain.QuotePricing
import com.leoho.buyledger.shared.domain.twdAmount

/**
 * 計算報價並轉成畫面的結果
 *
 * @param nameCollator 費用名稱的排序規則
 * @return 建議售價與成本明細，或算不出來的原因
 */
internal fun QuoteDraft.calculateEstimate(nameCollator: NameCollator): QuoteEstimate {
    val input = QuoteInput(
        fromCurrency = fromCurrency,
        rateSnapshot = snapshot,
        itemPrice = amount(QuoteAmountField.ITEM_PRICE),
        foreignDomesticShipping = amount(QuoteAmountField.FOREIGN_DOMESTIC_SHIPPING),
        domesticShippingTwd = amount(QuoteAmountField.DOMESTIC_SHIPPING_TWD),
        internationalShippingTwd = amount(QuoteAmountField.INTERNATIONAL_SHIPPING_TWD),
        targetMarginPercent = amount(QuoteAmountField.TARGET_MARGIN_PERCENT),
        feeEntries = feeEntries,
    )
    val pricing = QuotePricing.calculate(input)
    return when (val message = pricing.heroMessage) {
        QuotePricing.HeroMessage.RateUnavailable -> QuoteEstimate.RateUnavailable

        QuotePricing.HeroMessage.MarginTooHigh -> QuoteEstimate.ShareUnavailable

        QuotePricing.HeroMessage.NoEstimate, is QuotePricing.HeroMessage.Estimate -> {
            val estimate = message as? QuotePricing.HeroMessage.Estimate
            // 換算結果超過位數時 `QuotePricing` 當作 0，算出的售價不可以顯示
            val available = if (input.isConvertible) pricing.toAvailable(estimate, nameCollator) else null
            available ?: QuoteEstimate.OutOfRange
        }
    }
}

/** 來源幣別的金額換算成新台幣後，是否都在能表示的位數內；有可用的匯率時才有意義 */
private val QuoteInput.isConvertible: Boolean
    get() = fromCurrency == CurrencyCode.TWD ||
        rateSnapshot?.twdAmount(itemPrice + foreignDomesticShipping, fromCurrency) != null

/**
 * 把算得出建議售價的報價轉成畫面的值
 *
 * @param message 預估的獲利；售價是 0 時為 `null`
 * @param nameCollator 費用名稱的排序規則
 * @return 畫面的值；任何一個金額超過能表示的位數時為 `null`
 */
private fun QuotePricing.toAvailable(
    message: QuotePricing.HeroMessage.Estimate?,
    nameCollator: NameCollator,
): QuoteEstimate.Available? {
    val suggested = suggestedTwd?.toCanonicalText() ?: return null
    val totalCost = displayedTotalCostTwd.toCanonicalText() ?: return null
    val profit = message?.let {
        QuoteProfit(
            amountTwd = it.profitTwd.toCanonicalText() ?: return null,
            marginPercent = it.marginPercent.toCanonicalText() ?: return null,
        )
    }
    val costLines = estimatedSummary?.costLines(nameCollator).orEmpty().map { line ->
        QuoteCostLine(
            id = line.kind.identifier,
            kind = line.kind.toQuoteCostKind(),
            amountTwd = line.amount.toCanonicalText() ?: return null,
            share = costShare(line.amount),
        )
    }
    return QuoteEstimate.Available(
        suggestedTwd = suggested,
        profit = profit,
        costLines = costLines,
        totalCostTwd = totalCost,
    )
}

/**
 * 轉成畫面狀態的成本種類
 *
 * @return 對應的 [QuoteCostKind]
 */
private fun OrderSummary.CostKind.toQuoteCostKind(): QuoteCostKind = when (this) {
    OrderSummary.CostKind.ItemCost -> QuoteCostKind.ItemCost
    OrderSummary.CostKind.DomesticShipping -> QuoteCostKind.DomesticShipping
    OrderSummary.CostKind.InternationalShipping -> QuoteCostKind.InternationalShipping
    OrderSummary.CostKind.ForeignDomesticShipping -> QuoteCostKind.ForeignDomesticShipping
    is OrderSummary.CostKind.Fee -> QuoteCostKind.Fee(name)
}

/**
 * 捨去到能表示的位數，再寫成正規化十進位字串
 *
 * @return 正規化十進位字串；整數部分超過 38 位時為 `null`
 */
private fun BigDecimal.toCanonicalText(): String? =
    LedgerDecimal.truncatedToCanonicalDigits(this)?.let { CanonicalDecimal.format(it) }
