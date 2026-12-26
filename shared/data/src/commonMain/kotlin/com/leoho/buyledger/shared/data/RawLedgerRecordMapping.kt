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

/**
 * 把平台交來的訂單轉成領域型別
 *
 * @return 沒有照片的訂單；有讀不懂的值時是失敗，原因是指出欄位的 [PersistenceFailure.DataCorruption]
 */
public fun RawOrder.toLedgerOrder(): PersistenceResult<LedgerOrder> = converting {
    val values = RecordValues("LedgerOrder", id)
    LedgerOrder(
        id = id,
        customer = LedgerCustomer(
            name = customerName,
            initials = customerInitials,
            tier = values.storedValue("customerTier", customerTier),
        ),
        status = values.storedValue("status", status),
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
        paymentReceiptStatus = values.storedValue("paymentReceiptStatus", paymentReceiptStatus),
        photos = emptyList(),
        mergedSourceIds = mergedSourceIds,
        feeEntries = feeEntries.map { entry ->
            OrderFeeEntry(
                name = entry.name,
                calculation = values.storedValue("feeEntries.calculation", entry.calculation),
                rateBase = values.storedValue("feeEntries.rateBase", entry.rateBase),
                rounding = values.storedValue("feeEntries.rounding", entry.rounding),
                value = values.decimal("feeEntries.value", entry.value),
                origin = values.storedValue("feeEntries.origin", entry.origin),
            )
        },
    )
}

/**
 * 把平台交來的開團轉成領域型別
 *
 * @return 開團；[RawCampaign.status] 讀不懂時是失敗，原因是 [PersistenceFailure.DataCorruption]
 */
public fun RawCampaign.toCampaign(): PersistenceResult<Campaign> = converting {
    Campaign(
        id = id,
        name = name,
        openDate = Instant.fromEpochMilliseconds(openDateEpochMillis),
        closeDate = closeDateEpochMillis?.let(Instant::fromEpochMilliseconds),
        status = RecordValues("Campaign", id).storedValue("status", status),
        settledDate = settledDateEpochMillis?.let(Instant::fromEpochMilliseconds),
        notes = notes,
    )
}

/**
 * 把平台交來的費用項目轉成領域型別
 *
 * @return 費用項目；有讀不懂的值時是失敗，原因是 [PersistenceFailure.DataCorruption]
 */
public fun RawFeeItem.toFeeItemInfo(): PersistenceResult<FeeItemInfo> = converting {
    val values = RecordValues("FeeItem", name)
    FeeItemInfo(
        name = name,
        calculation = values.storedValue("calculation", calculation),
        rateBase = values.storedValue("rateBase", rateBase),
        rounding = values.storedValue("rounding", rounding),
        defaultValue = values.decimal("defaultValue", defaultValue),
        appliesToNewOrders = appliesToNewOrders,
    )
}

/**
 * 把平台交來的訂單來源轉成領域型別
 *
 * @return 訂單來源；有讀不懂的費用數值時是失敗，原因是 [PersistenceFailure.DataCorruption]
 */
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

/**
 * 把平台交來的付款方式轉成領域型別
 *
 * @return 付款方式
 */
public fun RawPaymentMethod.toPaymentMethodInfo(): PaymentMethodInfo =
    PaymentMethodInfo(name, PaymentMethodFlags(isCardless, isBankTransfer))

/**
 * 把平台交來的行事曆提醒轉成領域型別
 *
 * @return 行事曆提醒
 */
public fun RawReminderLink.toCampaignReminderLink(): CampaignReminderLink =
    CampaignReminderLink(campaignId, eventIdentifier, Instant.fromEpochMilliseconds(reminderEpochMillis))

/**
 * 把訂單轉成交給平台的型別
 *
 * @return 交給平台的訂單，照片不在裡面
 */
internal fun LedgerOrder.toRawOrder(): RawOrder = RawOrder(
    id = id,
    customerName = customer.name,
    customerInitials = customer.initials,
    customerTier = customer.tier.storedValue,
    status = status.storedValue,
    currency = currency.storedValue,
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
    paymentReceiptStatus = paymentReceiptStatus.storedValue,
    mergedSourceIds = mergedSourceIds,
    feeEntries = feeEntries.map { entry ->
        RawOrderFeeEntry(
            name = entry.name,
            calculation = entry.calculation.storedValue,
            rateBase = entry.rateBase.storedValue,
            rounding = entry.rounding.storedValue,
            value = CanonicalDecimal.format(entry.value),
            origin = entry.origin.storedValue,
        )
    },
)

/**
 * 把開團轉成交給平台的型別
 *
 * @return 交給平台的開團
 */
internal fun Campaign.toRawCampaign(): RawCampaign = RawCampaign(
    id = id,
    name = name,
    openDateEpochMillis = openDate.toEpochMilliseconds(),
    closeDateEpochMillis = closeDate?.toEpochMilliseconds(),
    status = status.storedValue,
    settledDateEpochMillis = settledDate?.toEpochMilliseconds(),
    notes = notes,
)

/**
 * 把費用項目轉成交給平台的型別
 *
 * @return 交給平台的費用項目
 */
internal fun FeeItemInfo.toRawFeeItem(): RawFeeItem = RawFeeItem(
    name = name,
    calculation = calculation.storedValue,
    rateBase = rateBase.storedValue,
    rounding = rounding.storedValue,
    defaultValue = CanonicalDecimal.format(defaultValue),
    appliesToNewOrders = appliesToNewOrders,
)

/**
 * 把訂單來源轉成交給平台的型別
 *
 * @return 交給平台的訂單來源
 */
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

/**
 * 把付款方式轉成交給平台的型別
 *
 * @return 交給平台的付款方式
 */
internal fun PaymentMethodInfo.toRawPaymentMethod(): RawPaymentMethod =
    RawPaymentMethod(name, flags.isCardless, flags.isBankTransfer)

/**
 * 把行事曆提醒轉成交給平台的型別
 *
 * @return 交給平台的行事曆提醒
 */
internal fun CampaignReminderLink.toRawReminderLink(): RawReminderLink =
    RawReminderLink(campaignId, eventIdentifier, reminderTimestamp.toEpochMilliseconds())

/**
 * 執行型別轉換 [convert]，丟出的例外轉成失敗
 *
 * @param T 轉換結果的型別
 * @param convert 把平台交來的值轉成領域型別
 * @return 成功時是轉換結果；有讀不懂的值時失敗原因是 [PersistenceFailure.DataCorruption]，
 *     其他例外是 [PersistenceFailure.FetchFailed]
 */
private inline fun <T> converting(convert: () -> T): PersistenceResult<T> =
    catchingFailure(PersistenceFailure::FetchFailed, convert)
