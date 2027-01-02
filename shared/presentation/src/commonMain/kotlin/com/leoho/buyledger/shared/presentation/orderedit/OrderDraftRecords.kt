package com.leoho.buyledger.shared.presentation.orderedit

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// 草稿 JSON 的結構；欄位名稱與意義改變時要加大格式版本

/**
 * 整份草稿
 *
 * @property version 格式版本
 * @property progress 產生草稿時的儲存進度
 * @property mode 儲存的方式與基底
 * @property input 使用者的輸入
 * @property initial 開啟表單時的輸入
 * @property hasEditedPhotos 是否刪除或加入過照片
 * @property needsPaymentMethodSelection 付款方式是否等著重新選擇
 * @property knownPaymentMethod 付款方式最近一次在主檔裡的名稱與分類；沒有時為 `null`
 */
@Serializable
internal data class DraftRecord(
    val version: Int,
    val progress: OrderDraftProgress,
    val mode: DraftModeRecord,
    val input: DraftInputRecord,
    val initial: DraftInputRecord,
    val hasEditedPhotos: Boolean,
    val needsPaymentMethodSelection: Boolean,
    val knownPaymentMethod: DraftPaymentMethodRecord?,
)

/**
 * 付款方式的名稱與分類
 *
 * @property name 名稱
 * @property isCardless 是否為無卡付款
 * @property isBankTransfer 是否為銀行匯款
 */
@Serializable
internal data class DraftPaymentMethodRecord(
    val name: String,
    val isCardless: Boolean,
    val isBankTransfer: Boolean,
)

/** 儲存的方式與基底 */
@Serializable
internal sealed class DraftModeRecord {

    /**
     * 新增訂單
     *
     * @property orderId 訂單編號
     */
    @Serializable
    @SerialName("new")
    data class New(val orderId: String) : DraftModeRecord()

    /**
     * 更新現有的訂單
     *
     * @property base 開啟表單時的訂單
     * @property basePhotoHashes 開啟表單時的照片雜湊
     */
    @Serializable
    @SerialName("existing")
    data class Existing(val base: DraftOrderRecord, val basePhotoHashes: List<String>) : DraftModeRecord()

    /**
     * 新增合併後的訂單
     *
     * @property orderId 訂單編號
     * @property sources 來源訂單，主訂單在前
     */
    @Serializable
    @SerialName("merge")
    data class Merge(val orderId: String, val sources: List<DraftOrderRecord>) : DraftModeRecord()
}

/**
 * 使用者的輸入
 *
 * @property customerName 客戶名稱
 * @property orderSource 訂單來源
 * @property categories 商品類別
 * @property status 訂單狀態的保存值
 * @property currency 幣別代碼
 * @property dateEpochMillis 訂單日期
 * @property paymentMethod 付款方式
 * @property reconciliationStatus 對帳狀態
 * @property campaignNames 所屬開團
 * @property paymentReceiptStatus 收款進度的保存值
 * @property itemCost 商品成本
 * @property domesticShipping 國內運費
 * @property internationalShipping 國際運費
 * @property foreignDomesticShipping 來源國的當地運費
 * @property chargedAmount 收款金額
 * @property cardlessDeductionAmount 無卡折抵
 * @property cardlessSupplementAmount 無卡補款
 * @property items 商品明細
 * @property fees 費用
 * @property notes 備註
 * @property photos 照片參照
 */
@Serializable
internal data class DraftInputRecord(
    val customerName: String,
    val orderSource: String,
    val categories: List<String>,
    val status: String,
    val currency: String,
    val dateEpochMillis: Long,
    val paymentMethod: String,
    val reconciliationStatus: String,
    val campaignNames: List<String>,
    val paymentReceiptStatus: String,
    val itemCost: DraftNumberRecord,
    val domesticShipping: DraftNumberRecord,
    val internationalShipping: DraftNumberRecord,
    val foreignDomesticShipping: DraftNumberRecord,
    val chargedAmount: DraftNumberRecord,
    val cardlessDeductionAmount: DraftNumberRecord,
    val cardlessSupplementAmount: DraftNumberRecord,
    val items: List<DraftItemRecord>,
    val fees: List<DraftFeeRecord>,
    val notes: String,
    val photos: List<DraftPhotoRecord>,
)

/**
 * 數值欄的輸入
 *
 * @property text 使用者輸入的文字
 * @property value 正規化十進位字串
 */
@Serializable
internal data class DraftNumberRecord(val text: String, val value: String)

/**
 * 一筆商品的輸入
 *
 * @property id 商品編號
 * @property name 商品名稱
 * @property quantityText 數量欄的文字
 * @property quantity 數量
 * @property unitPrice 單價
 */
@Serializable
internal data class DraftItemRecord(
    val id: String,
    val name: String,
    val quantityText: String,
    val quantity: Int,
    val unitPrice: DraftNumberRecord,
)

/**
 * 一筆費用的輸入
 *
 * @property entry 費用
 * @property text 數值欄的文字
 */
@Serializable
internal data class DraftFeeRecord(val entry: DraftFeeEntryRecord, val text: String)

/**
 * 一筆費用
 *
 * @property name 費用名稱
 * @property calculation 計算方式的保存值
 * @property rateBase 比例基準的保存值
 * @property rounding 捨入方式的保存值
 * @property value 正規化十進位字串
 * @property origin 費用來源的保存值
 */
@Serializable
internal data class DraftFeeEntryRecord(
    val name: String,
    val calculation: String,
    val rateBase: String,
    val rounding: String,
    val value: String,
    val origin: String,
)

/** 一張照片的參照 */
@Serializable
internal sealed class DraftPhotoRecord {

    /**
     * 已經保存的照片
     *
     * @property id 表單內的識別值
     * @property sha256 照片內容的雜湊
     * @property byteCount 照片的位元組數
     */
    @Serializable
    @SerialName("saved")
    data class Saved(
        val id: String,
        val sha256: String,
        val byteCount: Long,
    ) : DraftPhotoRecord()

    /**
     * 暫存目錄裡的照片
     *
     * @property id 表單內的識別值
     * @property path 暫存檔路徑
     */
    @Serializable
    @SerialName("staged")
    data class Staged(val id: String, val path: String) : DraftPhotoRecord()
}

/**
 * 基底訂單；不含照片，照片雜湊另外保存
 *
 * @property id 訂單編號
 * @property customerName 客戶名稱
 * @property customerInitials 客戶名稱的縮寫
 * @property customerTier 客戶等級的保存值
 * @property status 訂單狀態的保存值
 * @property currency 幣別代碼
 * @property dateEpochMillis 訂單日期
 * @property items 商品明細
 * @property itemCost 商品成本
 * @property domesticShipping 國內運費
 * @property internationalShipping 國際運費
 * @property foreignDomesticShipping 來源國的當地運費
 * @property chargedAmount 收款金額
 * @property cardlessDeductionAmount 無卡折抵
 * @property cardlessSupplementAmount 無卡補款
 * @property orderSource 訂單來源
 * @property categories 商品類別
 * @property paymentMethod 付款方式
 * @property notes 備註
 * @property reconciliationStatus 對帳狀態
 * @property campaignNames 所屬開團
 * @property paymentReceiptStatus 收款進度的保存值
 * @property mergedSourceIds 合併來源的訂單編號
 * @property feeEntries 費用
 */
@Serializable
internal data class DraftOrderRecord(
    val id: String,
    val customerName: String,
    val customerInitials: String,
    val customerTier: String,
    val status: String,
    val currency: String,
    val dateEpochMillis: Long,
    val items: List<DraftOrderItemRecord>,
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
    val feeEntries: List<DraftFeeEntryRecord>,
)

/**
 * 基底訂單的一筆商品
 *
 * @property id 商品編號
 * @property name 商品名稱
 * @property quantity 數量
 * @property unitPrice 單價
 */
@Serializable
internal data class DraftOrderItemRecord(
    val id: String,
    val name: String,
    val quantity: Int,
    val unitPrice: String,
)
