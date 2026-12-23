package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import kotlin.time.Instant

/** 只有必要欄位的訂單，測試以 `copy` 加上要驗證的內容 */
internal fun makeOrder(
    id: String,
    date: Instant = Instant.fromEpochMilliseconds(1_700_000_000_123),
    chargedAmount: BigDecimal = 100.toBigDecimal(),
) = LedgerOrder(
    id = id,
    customer = LedgerCustomer(name = "Customer", initials = "C", tier = CustomerTier.NEW),
    status = OrderStatus.CONFIRMED,
    currency = CurrencyCode.TWD,
    date = date,
    items = emptyList(),
    itemCost = BigDecimal.ZERO,
    domesticShipping = BigDecimal.ZERO,
    internationalShipping = BigDecimal.ZERO,
    foreignDomesticShipping = BigDecimal.ZERO,
    chargedAmount = chargedAmount,
    cardlessDeductionAmount = BigDecimal.ZERO,
    cardlessSupplementAmount = BigDecimal.ZERO,
    orderSource = "",
    categories = emptyList(),
    paymentMethod = "",
    notes = "",
    reconciliationStatus = "",
    campaignNames = emptyList(),
    paymentReceiptStatus = PaymentReceiptStatus.PENDING,
    photos = emptyList(),
    mergedSourceIds = emptyList(),
    feeEntries = emptyList(),
)
