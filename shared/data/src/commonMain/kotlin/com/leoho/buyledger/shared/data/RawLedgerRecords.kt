package com.leoho.buyledger.shared.data

/*
 * 平台與共用模組交換帳本資料的值型別
 *
 * 只有字串、整數與布林：金額、費率與比例是 `CanonicalDecimal` 的字串，時間是捨去到整毫秒的 epoch 毫秒，
 * 列舉是保存值。轉成領域型別的函式在 `RawLedgerRecordMapping.kt`
 */

/** 一筆訂單，不含照片；欄位的意義見 `LedgerOrder` */
public data class RawOrder(
    val id: String,
    val customerName: String,
    val customerInitials: String,
    val customerTier: String,
    val status: String,
    val currency: String,
    val dateEpochMillis: Long,
    val items: List<RawOrderItem>,
    val itemCost: String,
    val domesticShipping: String,
    val internationalShipping: String,
    val foreignDomesticShipping: String,
    val chargedAmount: String,
    val cardlessDeductionAmount: String,
    val cardlessSupplementAmount: String,
    val orderSource: String,
    val categories: List<String>,
    val paymentMethod: String,
    val notes: String,
    val reconciliationStatus: String,
    val campaignNames: List<String>,
    val paymentReceiptStatus: String,
    val mergedSourceIds: List<String>,
    val feeEntries: List<RawOrderFeeEntry>,
)

/** 訂單中的商品項目 */
public data class RawOrderItem(
    val id: String,
    val name: String,
    val quantity: Int,
    val unitPrice: String,
)

/** 訂單上的一筆費用 */
public data class RawOrderFeeEntry(
    val name: String,
    val calculation: String,
    val rateBase: String,
    val rounding: String,
    val value: String,
    val origin: String,
)

/** 一次開團 */
public data class RawCampaign(
    val id: String,
    val name: String,
    val openDateEpochMillis: Long,
    val closeDateEpochMillis: Long?,
    val status: String,
    val settledDateEpochMillis: Long?,
    val notes: String,
)

/** 開團在系統行事曆的提醒 */
public data class RawReminderLink(
    val campaignId: String,
    val eventIdentifier: String,
    val reminderEpochMillis: Long,
)

/** 付款方式主檔的一筆 */
public data class RawPaymentMethod(
    val name: String,
    val isCardless: Boolean,
    val isBankTransfer: Boolean,
)

/** 費用項目主檔的一筆 */
public data class RawFeeItem(
    val name: String,
    val calculation: String,
    val rateBase: String,
    val rounding: String,
    val defaultValue: String,
    val appliesToNewOrders: Boolean,
)

/** 訂單來源主檔的一筆 */
public data class RawOrderSource(
    val name: String,
    val fees: List<RawFeeValue>,
    val acceptedPaymentMethods: List<RawAcceptedPaymentMethod>,
)

/** 訂單來源接受的一種付款方式 */
public data class RawAcceptedPaymentMethod(
    val paymentMethodName: String,
    val fees: List<RawFeeValue>,
)

/** 訂單來源或付款方式替一個費用項目設定的數值 */
public data class RawFeeValue(
    val feeItemName: String,
    val value: String,
)
