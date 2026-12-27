package com.leoho.buyledger.shared.presentation.orderedit

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.enumFromStoredValue
import kotlin.time.Instant
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.intOrNull

/** 草稿的格式版本；欄位或意義改變時加一 */
private const val DRAFT_VERSION = 2

/** 保存格式版本的鍵 */
private const val VERSION_KEY = "version"

/** 合併草稿的來源筆數 */
private const val MERGE_SOURCE_COUNT = 2

/**
 * 把草稿轉成字串
 *
 * @param draft 草稿
 * @return 帶格式版本的 JSON
 */
internal fun encodeOrderDraft(draft: OrderDraft): String =
    Json.encodeToString(DraftRecord.serializer(), draft.toRecord())

/**
 * 讀回 [OrderDraft.encoded] 產生的字串
 *
 * @param text 保存的字串
 * @return 讀回的結果；任何讀不懂的內容都是失敗，不以預設值補齊
 */
public fun decodeOrderDraft(text: String): OrderDraftDecoding = try {
    val element = Json.parseToJsonElement(text)
    val version = ((element as? JsonObject)?.get(VERSION_KEY) as? JsonPrimitive)?.intOrNull
    when (version) {
        null -> OrderDraftDecoding.Unreadable
        DRAFT_VERSION -> {
            val record = Json.decodeFromJsonElement(DraftRecord.serializer(), element)
            OrderDraftDecoding.Decoded(OrderDraft(record.toSession(), record.progress))
        }
        else -> OrderDraftDecoding.UnsupportedVersion
    }
} catch (_: IllegalArgumentException) {
    // SerializationException 與不認得的保存值都是 IllegalArgumentException
    OrderDraftDecoding.Unreadable
}

/**
 * 轉成保存格式
 *
 * @return 帶目前格式版本的草稿
 */
private fun OrderDraft.toRecord(): DraftRecord = DraftRecord(
    version = DRAFT_VERSION,
    progress = progress,
    mode = session.mode.toRecord(),
    input = session.input.toRecord(),
    initial = session.initial.toRecord(),
    hasEditedPhotos = session.hasEditedPhotos,
    needsPaymentMethodSelection = session.needsPaymentMethodSelection,
    knownPaymentMethod = session.knownPaymentMethod?.let {
        DraftPaymentMethodRecord(it.name, it.flags.isCardless, it.flags.isBankTransfer)
    },
)

/**
 * 轉回表單內容
 *
 * @return 表單內容
 * @throws IllegalArgumentException 有不認得的保存值或讀不懂的數字
 */
private fun DraftRecord.toSession(): OrderEditSession = OrderEditSession(
    mode = mode.toMode(),
    input = input.toInput(),
    initial = initial.toInput(),
    hasEditedPhotos = hasEditedPhotos,
    needsPaymentMethodSelection = needsPaymentMethodSelection,
    knownPaymentMethod = knownPaymentMethod?.let {
        PaymentMethodInfo(it.name, PaymentMethodFlags(it.isCardless, it.isBankTransfer))
    },
)

/**
 * 轉成保存格式
 *
 * @return 儲存方式與基底
 */
private fun OrderEditMode.toRecord(): DraftModeRecord = when (this) {
    is OrderEditMode.New -> DraftModeRecord.New(orderId)
    is OrderEditMode.Existing -> DraftModeRecord.Existing(base.toRecord(), basePhotoHashes)
    is OrderEditMode.Merge -> DraftModeRecord.Merge(orderId, sources.map { it.toRecord() })
}

/**
 * 轉回儲存方式與基底
 *
 * @return 儲存方式與基底
 * @throws IllegalArgumentException 合併來源不是兩筆，或基底讀不懂
 */
private fun DraftModeRecord.toMode(): OrderEditMode = when (this) {
    is DraftModeRecord.New -> OrderEditMode.New(orderId)
    is DraftModeRecord.Existing -> OrderEditMode.Existing(base.toOrder(), basePhotoHashes)
    is DraftModeRecord.Merge -> {
        require(sources.size == MERGE_SOURCE_COUNT) { "合併草稿的來源筆數不對" }
        OrderEditMode.Merge(orderId, sources.map { it.toOrder() })
    }
}

/**
 * 轉成保存格式
 *
 * @return 使用者的輸入
 */
private fun OrderEditInput.toRecord(): DraftInputRecord = DraftInputRecord(
    customerName = customerName,
    orderSource = orderSource,
    categories = categories,
    status = status.storedValue,
    currency = currency.storedValue,
    dateEpochMillis = date.toEpochMilliseconds(),
    paymentMethod = paymentMethod,
    reconciliationStatus = reconciliationStatus,
    campaignNames = campaignNames,
    paymentReceiptStatus = paymentReceiptStatus.storedValue,
    itemCost = itemCost.toRecord(),
    domesticShipping = domesticShipping.toRecord(),
    internationalShipping = internationalShipping.toRecord(),
    foreignDomesticShipping = foreignDomesticShipping.toRecord(),
    chargedAmount = chargedAmount.toRecord(),
    cardlessDeductionAmount = cardlessDeductionAmount.toRecord(),
    cardlessSupplementAmount = cardlessSupplementAmount.toRecord(),
    items = items.map {
        DraftItemRecord(it.id, it.name, it.quantity.text, it.quantity.value, it.unitPrice.toRecord())
    },
    fees = fees.map { DraftFeeRecord(it.entry.toRecord(), it.text) },
    notes = notes,
    photos = photos.map { it.toRecord() },
)

/**
 * 轉回使用者的輸入
 *
 * @return 使用者的輸入
 * @throws IllegalArgumentException 有不認得的保存值或讀不懂的數字
 */
private fun DraftInputRecord.toInput(): OrderEditInput = OrderEditInput(
    customerName = customerName,
    orderSource = orderSource,
    categories = categories,
    status = enumFromStoredValue<OrderStatus>(status).getOrThrow(),
    currency = CurrencyCode(currency),
    date = Instant.fromEpochMilliseconds(dateEpochMillis),
    paymentMethod = paymentMethod,
    reconciliationStatus = reconciliationStatus,
    campaignNames = campaignNames,
    paymentReceiptStatus = enumFromStoredValue<PaymentReceiptStatus>(paymentReceiptStatus).getOrThrow(),
    itemCost = itemCost.toInput(),
    domesticShipping = domesticShipping.toInput(),
    internationalShipping = internationalShipping.toInput(),
    foreignDomesticShipping = foreignDomesticShipping.toInput(),
    chargedAmount = chargedAmount.toInput(),
    cardlessDeductionAmount = cardlessDeductionAmount.toInput(),
    cardlessSupplementAmount = cardlessSupplementAmount.toInput(),
    items = items.map {
        ItemInput(it.id, it.name, QuantityInput(it.quantityText, it.quantity), it.unitPrice.toInput())
    },
    fees = fees.map { FeeInput(it.entry.toEntry(), it.text) },
    notes = notes,
    photos = photos.map { it.toPhoto() },
)

/**
 * 讀出正規化十進位字串
 *
 * @param text 保存的字串
 * @return 數值
 * @throws IllegalArgumentException 不是十進位數字或超過位數上限
 */
private fun decimal(text: String): BigDecimal =
    requireNotNull(CanonicalDecimal.parse(text)) { "草稿的數字讀不懂" }

/**
 * 轉成保存格式
 *
 * @return 文字與數值
 */
private fun NumberInput.toRecord(): DraftNumberRecord = DraftNumberRecord(text, CanonicalDecimal.format(value))

/**
 * 轉回數值欄的輸入
 *
 * @return 數值欄的輸入
 * @throws IllegalArgumentException 數值讀不懂
 */
private fun DraftNumberRecord.toInput(): NumberInput = NumberInput(text, decimal(value))

/**
 * 轉成保存格式
 *
 * @return 費用
 */
private fun OrderFeeEntry.toRecord(): DraftFeeEntryRecord = DraftFeeEntryRecord(
    name = name,
    calculation = calculation.storedValue,
    rateBase = rateBase.storedValue,
    rounding = rounding.storedValue,
    value = CanonicalDecimal.format(value),
    origin = origin.storedValue,
)

/**
 * 轉回費用
 *
 * @return 費用
 * @throws IllegalArgumentException 有不認得的保存值或讀不懂的數字
 */
private fun DraftFeeEntryRecord.toEntry(): OrderFeeEntry = OrderFeeEntry(
    name = name,
    calculation = enumFromStoredValue<FeeCalculation>(calculation).getOrThrow(),
    rateBase = enumFromStoredValue<FeeRateBase>(rateBase).getOrThrow(),
    rounding = enumFromStoredValue<FeeRounding>(rounding).getOrThrow(),
    value = decimal(value),
    origin = enumFromStoredValue<FeeEntryOrigin>(origin).getOrThrow(),
)

/**
 * 轉成保存格式
 *
 * @return 照片參照
 */
private fun OrderEditPhoto.toRecord(): DraftPhotoRecord = when (this) {
    is OrderEditPhoto.Saved -> DraftPhotoRecord.Saved(id, sha256, byteCount)
    is OrderEditPhoto.Staged -> DraftPhotoRecord.Staged(id, path)
}

/**
 * 轉回照片參照
 *
 * @return 照片參照
 */
private fun DraftPhotoRecord.toPhoto(): OrderEditPhoto = when (this) {
    is DraftPhotoRecord.Saved -> OrderEditPhoto.Saved(id, sha256, byteCount)
    is DraftPhotoRecord.Staged -> OrderEditPhoto.Staged(id, path)
}

/**
 * 轉成保存格式
 *
 * @return 不含照片的訂單
 */
private fun LedgerOrder.toRecord(): DraftOrderRecord = DraftOrderRecord(
    id = id,
    customerName = customer.name,
    customerInitials = customer.initials,
    customerTier = customer.tier.storedValue,
    status = status.storedValue,
    currency = currency.storedValue,
    dateEpochMillis = date.toEpochMilliseconds(),
    items = items.map { DraftOrderItemRecord(it.id, it.name, it.quantity, CanonicalDecimal.format(it.unitPrice)) },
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
    feeEntries = feeEntries.map { it.toRecord() },
)

/**
 * 轉回基底訂單
 *
 * @return 照片是空清單的訂單，和讀取基底時相同
 * @throws IllegalArgumentException 有不認得的保存值或讀不懂的數字
 */
private fun DraftOrderRecord.toOrder(): LedgerOrder = LedgerOrder(
    id = id,
    customer = LedgerCustomer(
        name = customerName,
        initials = customerInitials,
        tier = enumFromStoredValue<CustomerTier>(customerTier).getOrThrow(),
    ),
    status = enumFromStoredValue<OrderStatus>(status).getOrThrow(),
    currency = CurrencyCode(currency),
    date = Instant.fromEpochMilliseconds(dateEpochMillis),
    items = items.map { LedgerOrderItem(it.id, it.name, it.quantity, decimal(it.unitPrice)) },
    itemCost = decimal(itemCost),
    domesticShipping = decimal(domesticShipping),
    internationalShipping = decimal(internationalShipping),
    foreignDomesticShipping = decimal(foreignDomesticShipping),
    chargedAmount = decimal(chargedAmount),
    cardlessDeductionAmount = decimal(cardlessDeductionAmount),
    cardlessSupplementAmount = decimal(cardlessSupplementAmount),
    orderSource = orderSource,
    categories = categories,
    paymentMethod = paymentMethod,
    notes = notes,
    reconciliationStatus = reconciliationStatus,
    campaignNames = campaignNames,
    paymentReceiptStatus = enumFromStoredValue<PaymentReceiptStatus>(paymentReceiptStatus).getOrThrow(),
    photos = emptyList(),
    mergedSourceIds = mergedSourceIds,
    feeEntries = feeEntries.map { it.toEntry() },
)
