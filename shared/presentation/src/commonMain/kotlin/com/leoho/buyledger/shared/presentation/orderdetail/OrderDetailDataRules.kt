package com.leoho.buyledger.shared.presentation.orderdetail

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.OrderSummary
import com.leoho.buyledger.shared.domain.canMerge
import com.leoho.buyledger.shared.domain.displayId
import com.leoho.buyledger.shared.domain.selectableStatuses
import com.leoho.buyledger.shared.domain.subtotal
import com.leoho.buyledger.shared.domain.summary
import com.leoho.buyledger.shared.presentation.statistics.toCanonicalText
import com.leoho.buyledger.shared.presentation.toOptions

/**
 * 整理成詳情的顯示內容
 *
 * @param collator 費用項目名稱的排序規則
 * @return 顯示內容
 */
internal fun LedgerOrder.toDetailData(collator: NameCollator): OrderDetailData {
    val totals = summary
    return OrderDetailData(
        id = id,
        displayId = displayId,
        customerName = customer.name,
        status = status,
        dateEpochMillis = date.toEpochMilliseconds(),
        currencyCode = currency.storedValue,
        orderSource = orderSource.trimmedWhitespace().takeIf { it.isNotEmpty() },
        categories = categories.withoutBlanks(),
        campaignNames = campaignNames.withoutBlanks(),
        financials = totals.toFinancials(),
        cardless = toCardless(),
        costBreakdown = totals.toCostBreakdown(collator),
        items = items.map { OrderDetailItem(it.id, it.name, it.quantity, it.subtotal.toCanonicalText()) },
        notes = notes.takeIf { it.trimmedWhitespace().isNotEmpty() },
        statusOptions = status.selectableStatuses().toOptions(),
        canMerge = status.canMerge(),
    )
}

/**
 * 去除每個名稱的前後空白並略過空名稱，保留原有順序
 *
 * @return 有內容的名稱
 */
private fun List<String>.withoutBlanks(): List<String> =
    map { it.trimmedWhitespace() }.filter { it.isNotEmpty() }

/**
 * 整理獲利與收款摘要
 *
 * @return 摘要
 */
private fun OrderSummary.toFinancials(): OrderDetailFinancials = OrderDetailFinancials(
    revenue = revenue.toCanonicalText(),
    totalCost = totalCost.toCanonicalText(),
    fees = fees.toCanonicalText(),
    profit = profit.toCanonicalText(),
    isProfitNegative = profit < BigDecimal.ZERO,
    margin = if (revenue > BigDecimal.ZERO) margin.toCanonicalText() else null,
)

/**
 * 整理無卡明細
 *
 * @return 有折抵或補款金額時的明細，否則是 `null`
 */
private fun LedgerOrder.toCardless(): OrderDetailCardless? {
    if (cardlessDeductionAmount <= BigDecimal.ZERO && cardlessSupplementAmount <= BigDecimal.ZERO) return null
    return OrderDetailCardless(
        deductionAmount = cardlessDeductionAmount.toCanonicalText(),
        supplementAmount = cardlessSupplementAmount.toCanonicalText(),
    )
}

/**
 * 整理成本拆解，金額不大於 0 的項目不列出
 *
 * @param collator 費用項目名稱的排序規則
 * @return 總成本大於 0 時的拆解，否則是 `null`
 */
private fun OrderSummary.toCostBreakdown(collator: NameCollator): OrderDetailCostBreakdown? {
    if (totalCost <= BigDecimal.ZERO) return null
    var feeCount = 0
    val components = costLines(collator).filter { it.amount > BigDecimal.ZERO }.map { line ->
        val feeName = (line.kind as? OrderSummary.CostKind.Fee)?.name
        OrderDetailCostComponent(
            identifier = line.kind.identifier,
            kind = line.kind.toDetailKind(),
            feeName = feeName,
            amount = line.amount.toCanonicalText(),
            feeIndex = feeName?.let { feeCount++ },
        )
    }
    return OrderDetailCostBreakdown(totalCost.toCanonicalText(), components)
}

/**
 * 轉成詳情使用的種類
 *
 * @return 成本項目的種類
 */
private fun OrderSummary.CostKind.toDetailKind(): OrderDetailCostKind = when (this) {
    OrderSummary.CostKind.ItemCost -> OrderDetailCostKind.ITEM_COST
    OrderSummary.CostKind.DomesticShipping -> OrderDetailCostKind.DOMESTIC_SHIPPING
    OrderSummary.CostKind.InternationalShipping -> OrderDetailCostKind.INTERNATIONAL_SHIPPING
    OrderSummary.CostKind.ForeignDomesticShipping -> OrderDetailCostKind.FOREIGN_DOMESTIC_SHIPPING
    is OrderSummary.CostKind.Fee -> OrderDetailCostKind.FEE
}
