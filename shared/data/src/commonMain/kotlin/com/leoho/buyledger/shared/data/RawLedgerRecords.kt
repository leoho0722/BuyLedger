package com.leoho.buyledger.shared.data

/*
 * 平台與共用模組交換帳本資料的值型別
 *
 * 只有字串、整數與布林：金額、費率與比例是 `CanonicalDecimal` 的字串，時間是捨去到整毫秒的 epoch 毫秒，
 * 列舉是保存值。轉成領域型別的函式在 `RawLedgerRecordMapping.kt`
 */

/**
 * 一筆訂單，欄位對應 `LedgerOrder` 但不含照片；金額除了商品單價都是新台幣
 *
 * @property id 訂單編號
 * @property customerName 客戶名稱
 * @property customerInitials 顯示在頭像上的姓名縮寫
 * @property customerTier 客戶分級的保存值
 * @property status 訂單狀態的保存值
 * @property currency 商品幣別的 ISO 4217 代碼
 * @property dateEpochMillis 訂單日期，epoch 毫秒
 * @property items 商品項目
 * @property itemCost 商品成本
 * @property domesticShipping 國內運費
 * @property internationalShipping 國際運費
 * @property foreignDomesticShipping 商品來源國的當地運費
 * @property chargedAmount 向客戶收取的金額
 * @property cardlessDeductionAmount 無卡付款的折抵金額
 * @property cardlessSupplementAmount 無卡付款的補款金額
 * @property orderSource 訂單來源名稱
 * @property categories 商品類別名稱
 * @property paymentMethod 付款方式名稱
 * @property notes 備註；沒有時為空字串
 * @property reconciliationStatus 對帳狀態；不需要對帳時為空字串
 * @property campaignNames 所屬的開團名稱；散單為空清單
 * @property paymentReceiptStatus 收款進度的保存值
 * @property mergedSourceIds 合併前的訂單編號；不是合併產生的訂單為空清單
 * @property feeEntries 費用清單
 */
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

/**
 * 訂單中的商品項目
 *
 * @property id 商品項目的識別碼
 * @property name 商品名稱
 * @property quantity 商品數量
 * @property unitPrice 商品單價，以訂單的幣別計
 */
public data class RawOrderItem(
    val id: String,
    val name: String,
    val quantity: Int,
    val unitPrice: String,
)

/**
 * 訂單上的一筆費用
 *
 * @property name 費用名稱
 * @property calculation 計算方式的保存值
 * @property rateBase 比例基準的保存值；固定金額時不使用
 * @property rounding 尾數處理方式的保存值
 * @property value 比例存小數 (5% 是 0.05)，固定金額存新台幣金額
 * @property origin 費用來源的保存值
 */
public data class RawOrderFeeEntry(
    val name: String,
    val calculation: String,
    val rateBase: String,
    val rounding: String,
    val value: String,
    val origin: String,
)

/**
 * 一次開團
 *
 * @property id 開團的識別碼
 * @property name 開團名稱
 * @property openDateEpochMillis 開團日期，epoch 毫秒
 * @property closeDateEpochMillis 結單日期，epoch 毫秒；`null` 表示持續收單
 * @property status 收單狀態的保存值
 * @property settledDateEpochMillis 結團日期，epoch 毫秒；`null` 表示尚未結團
 * @property notes 備註；沒有時為空字串
 */
public data class RawCampaign(
    val id: String,
    val name: String,
    val openDateEpochMillis: Long,
    val closeDateEpochMillis: Long?,
    val status: String,
    val settledDateEpochMillis: Long?,
    val notes: String,
)

/**
 * 開團在系統行事曆的提醒
 *
 * @property campaignId 開團的識別碼
 * @property eventIdentifier 行事曆事件的識別碼
 * @property reminderEpochMillis 提醒的時間，epoch 毫秒
 */
public data class RawReminderLink(
    val campaignId: String,
    val eventIdentifier: String,
    val reminderEpochMillis: Long,
)

/**
 * 付款方式主檔的一筆
 *
 * @property name 付款方式名稱
 * @property isCardless 是否為無卡付款
 * @property isBankTransfer 是否為銀行匯款
 */
public data class RawPaymentMethod(
    val name: String,
    val isCardless: Boolean,
    val isBankTransfer: Boolean,
)

/**
 * 費用項目主檔的一筆
 *
 * @property name 費用項目名稱
 * @property calculation 計算方式的保存值
 * @property rateBase 比例基準的保存值；固定金額時不使用
 * @property rounding 尾數處理方式的保存值
 * @property defaultValue 預設值；比例存小數，固定金額存新台幣金額
 * @property appliesToNewOrders 新訂單是否自動帶入
 */
public data class RawFeeItem(
    val name: String,
    val calculation: String,
    val rateBase: String,
    val rounding: String,
    val defaultValue: String,
    val appliesToNewOrders: Boolean,
)

/**
 * 訂單來源主檔的一筆
 *
 * @property name 訂單來源名稱
 * @property fees 選擇這個來源時帶入的費用
 * @property acceptedPaymentMethods 這個來源接受的付款方式
 */
public data class RawOrderSource(
    val name: String,
    val fees: List<RawFeeValue>,
    val acceptedPaymentMethods: List<RawAcceptedPaymentMethod>,
)

/**
 * 訂單來源接受的一種付款方式
 *
 * @property paymentMethodName 付款方式名稱
 * @property fees 選擇這個付款方式時帶入的費用
 */
public data class RawAcceptedPaymentMethod(
    val paymentMethodName: String,
    val fees: List<RawFeeValue>,
)

/**
 * 訂單來源或付款方式替一個費用項目設定的數值
 *
 * @property feeItemName 費用項目名稱
 * @property value 比例存小數 (5% 是 0.05)，固定金額存新台幣金額
 */
public data class RawFeeValue(
    val feeItemName: String,
    val value: String,
)
