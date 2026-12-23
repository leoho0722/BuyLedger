package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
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

private inline fun <T> converting(convert: () -> T): PersistenceResult<T> =
    catchingFailure(PersistenceFailure::FetchFailed, convert)
