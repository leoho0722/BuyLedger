package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import kotlin.time.Instant

/** 「が」的兩種寫法，內容不同但是同一個字 */
internal const val COMPOSED_NAME = "\u304C"
internal const val DECOMPOSED_NAME = "\u304B\u3099"

/** 測試用的十進位數值 */
internal fun decimal(text: String): BigDecimal = BigDecimal.parseString(text)

/** 測試用的訂單，只指定和測試有關的欄位 */
internal fun makeOrder(
    id: String = "order",
    customerName: String = "Amy",
    status: OrderStatus = OrderStatus.CONFIRMED,
    date: Instant = Instant.parse("2026-12-01T00:00:00Z"),
    itemCost: BigDecimal = BigDecimal.ZERO,
    chargedAmount: BigDecimal = BigDecimal.ZERO,
    categories: List<String> = emptyList(),
    paymentMethod: String = "",
    campaignNames: List<String> = emptyList(),
    feeEntries: List<OrderFeeEntry> = emptyList(),
) = LedgerOrder(
    id = id,
    customer = LedgerCustomer(name = customerName, initials = "", tier = CustomerTier.REGULAR),
    status = status,
    currency = CurrencyCode.TWD,
    date = date,
    items = emptyList(),
    itemCost = itemCost,
    domesticShipping = BigDecimal.ZERO,
    internationalShipping = BigDecimal.ZERO,
    foreignDomesticShipping = BigDecimal.ZERO,
    chargedAmount = chargedAmount,
    cardlessDeductionAmount = BigDecimal.ZERO,
    cardlessSupplementAmount = BigDecimal.ZERO,
    orderSource = "",
    categories = categories,
    paymentMethod = paymentMethod,
    notes = "",
    reconciliationStatus = "",
    campaignNames = campaignNames,
    paymentReceiptStatus = PaymentReceiptStatus.PENDING,
    photos = emptyList(),
    mergedSourceIds = emptyList(),
    feeEntries = feeEntries,
)

/** 測試用的比例費用 */
internal fun makeRateFee(
    name: String = "Fee",
    value: BigDecimal,
    rateBase: FeeRateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding: FeeRounding = FeeRounding.UNROUNDED,
) = OrderFeeEntry(
    name = name,
    calculation = FeeCalculation.RATE,
    rateBase = rateBase,
    rounding = rounding,
    value = value,
    origin = FeeEntryOrigin.OTHER,
)
