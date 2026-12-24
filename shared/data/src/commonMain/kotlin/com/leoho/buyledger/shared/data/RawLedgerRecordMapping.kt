package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.records.RecordValues
import kotlin.time.Instant

/** 轉成沒有照片的訂單；有讀不懂的值時回傳 [PersistenceFailure.DataCorruption] 並指出欄位 */
public fun RawOrder.toLedgerOrder(): PersistenceResult<LedgerOrder> = converting {
    val values = RecordValues("LedgerOrder", id)
    LedgerOrder(
        id = id,
        customer = LedgerCustomer(
            name = customerName,
            initials = customerInitials,
            tier = values.rawValue("customerTier", customerTier),
        ),
        status = values.rawValue("status", status),
        currency = CurrencyCode(currency),
        date = Instant.fromEpochMilliseconds(dateEpochMillis),
        items = items.map { item ->
            LedgerOrderItem(item.id, item.name, item.quantity, values.decimal("items.unitPrice", item.unitPrice))
        },
        itemCost = values.decimal("itemCost", itemCost),
        domesticShipping = values.decimal("domesticShipping", domesticShipping),
        internationalShipping = values.decimal("internationalShipping", internationalShipping),
        foreignDomesticShipping = values.decimal("foreignDomesticShipping", foreignDomesticShipping),
        chargedAmount = values.decimal("chargedAmount", chargedAmount),
        cardlessDeductionAmount = values.decimal("cardlessDeductionAmount", cardlessDeductionAmount),
        cardlessSupplementAmount = values.decimal("cardlessSupplementAmount", cardlessSupplementAmount),
        orderSource = orderSource,
        categories = categories,
        paymentMethod = paymentMethod,
        notes = notes,
        reconciliationStatus = reconciliationStatus,
        campaignNames = campaignNames,
        paymentReceiptStatus = values.rawValue("paymentReceiptStatus", paymentReceiptStatus),
        photos = emptyList(),
        mergedSourceIds = mergedSourceIds,
        feeEntries = feeEntries.map { entry ->
            OrderFeeEntry(
                name = entry.name,
                calculation = values.rawValue("feeEntries.calculation", entry.calculation),
                rateBase = values.rawValue("feeEntries.rateBase", entry.rateBase),
                rounding = values.rawValue("feeEntries.rounding", entry.rounding),
                value = values.decimal("feeEntries.value", entry.value),
                origin = values.rawValue("feeEntries.origin", entry.origin),
            )
        },
    )
}

/** 轉成開團；有讀不懂的值時回傳 [PersistenceFailure.DataCorruption] */
public fun RawCampaign.toCampaign(): PersistenceResult<Campaign> = converting {
    Campaign(
        id = id,
        name = name,
        openDate = Instant.fromEpochMilliseconds(openDateEpochMillis),
        closeDate = closeDateEpochMillis?.let(Instant::fromEpochMilliseconds),
        status = RecordValues("Campaign", id).rawValue("status", status),
        settledDate = settledDateEpochMillis?.let(Instant::fromEpochMilliseconds),
        notes = notes,
    )
}

/** 轉成費用項目；有讀不懂的值時回傳 [PersistenceFailure.DataCorruption] */
public fun RawFeeItem.toFeeItemInfo(): PersistenceResult<FeeItemInfo> = converting {
    val values = RecordValues("FeeItem", name)
    FeeItemInfo(
        name = name,
        calculation = values.rawValue("calculation", calculation),
        rateBase = values.rawValue("rateBase", rateBase),
        rounding = values.rawValue("rounding", rounding),
        defaultValue = values.decimal("defaultValue", defaultValue),
        appliesToNewOrders = appliesToNewOrders,
    )
}

/** 轉成訂單來源；有讀不懂的值時回傳 [PersistenceFailure.DataCorruption] */
public fun RawOrderSource.toOrderSourceInfo(): PersistenceResult<OrderSourceInfo> = converting {
    val values = RecordValues("OrderSource", name)
    fun convert(field: String, fees: List<RawFeeValue>) =
        fees.map { FeeItemValue(it.feeItemName, values.decimal(field, it.value)) }

    OrderSourceInfo(
        name = name,
        fees = convert("fees.value", fees),
        acceptedPaymentMethods = acceptedPaymentMethods.map {
            AcceptedPaymentMethod(it.paymentMethodName, convert("acceptedPaymentMethods.fees.value", it.fees))
        },
    )
}

/** 轉成付款方式 */
public fun RawPaymentMethod.toPaymentMethodInfo(): PaymentMethodInfo =
    PaymentMethodInfo(name, PaymentMethodFlags(isCardless, isBankTransfer))

/** 轉成行事曆提醒 */
public fun RawReminderLink.toCampaignReminderLink(): CampaignReminderLink =
    CampaignReminderLink(campaignId, eventIdentifier, Instant.fromEpochMilliseconds(reminderEpochMillis))

/** 轉成交給平台的訂單；照片不在裡面 */
internal fun LedgerOrder.toRawOrder(): RawOrder = RawOrder(
    id = id,
    customerName = customer.name,
    customerInitials = customer.initials,
    customerTier = customer.tier.rawValue,
    status = status.rawValue,
    currency = currency.rawValue,
    dateEpochMillis = date.toEpochMilliseconds(),
    items = items.map { RawOrderItem(it.id, it.name, it.quantity, CanonicalDecimal.format(it.unitPrice)) },
    itemCost = CanonicalDecimal.format(itemCost),
    domesticShipping = CanonicalDecimal.format(domesticShipping),
    internationalShipping = CanonicalDecimal.format(internationalShipping),
    foreignDomesticShipping = CanonicalDecimal.format(foreignDomesticShipping),
    chargedAmount = CanonicalDecimal.format(chargedAmount),
    cardlessDeductionAmount = CanonicalDecimal.format(cardlessDeductionAmount),
    cardlessSupplementAmount = CanonicalDecimal.format(cardlessSupplementAmount),
    orderSource = orderSource,
    categories = categories,
    paymentMethod = paymentMethod,
    notes = notes,
    reconciliationStatus = reconciliationStatus,
    campaignNames = campaignNames,
    paymentReceiptStatus = paymentReceiptStatus.rawValue,
    mergedSourceIds = mergedSourceIds,
    feeEntries = feeEntries.map { entry ->
        RawOrderFeeEntry(
            name = entry.name,
            calculation = entry.calculation.rawValue,
            rateBase = entry.rateBase.rawValue,
            rounding = entry.rounding.rawValue,
            value = CanonicalDecimal.format(entry.value),
            origin = entry.origin.rawValue,
        )
    },
)

/** 轉成交給平台的開團 */
internal fun Campaign.toRawCampaign(): RawCampaign = RawCampaign(
    id = id,
    name = name,
    openDateEpochMillis = openDate.toEpochMilliseconds(),
    closeDateEpochMillis = closeDate?.toEpochMilliseconds(),
    status = status.rawValue,
    settledDateEpochMillis = settledDate?.toEpochMilliseconds(),
    notes = notes,
)

/** 轉成交給平台的費用項目 */
internal fun FeeItemInfo.toRawFeeItem(): RawFeeItem = RawFeeItem(
    name = name,
    calculation = calculation.rawValue,
    rateBase = rateBase.rawValue,
    rounding = rounding.rawValue,
    defaultValue = CanonicalDecimal.format(defaultValue),
    appliesToNewOrders = appliesToNewOrders,
)

/** 轉成交給平台的訂單來源 */
internal fun OrderSourceInfo.toRawOrderSource(): RawOrderSource {
    fun convert(fees: List<FeeItemValue>) =
        fees.map { RawFeeValue(it.feeItemName, CanonicalDecimal.format(it.value)) }

    return RawOrderSource(
        name = name,
        fees = convert(fees),
        acceptedPaymentMethods = acceptedPaymentMethods.map {
            RawAcceptedPaymentMethod(it.paymentMethodName, convert(it.fees))
        },
    )
}

/** 轉成交給平台的付款方式 */
internal fun PaymentMethodInfo.toRawPaymentMethod(): RawPaymentMethod =
    RawPaymentMethod(name, flags.isCardless, flags.isBankTransfer)

/** 轉成交給平台的行事曆提醒 */
internal fun CampaignReminderLink.toRawReminderLink(): RawReminderLink =
    RawReminderLink(campaignId, eventIdentifier, reminderTimestamp.toEpochMilliseconds())

private inline fun <T> converting(convert: () -> T): PersistenceResult<T> =
    catchingFailure(PersistenceFailure::FetchFailed, convert)
