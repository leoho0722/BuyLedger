package com.leoho.buyledger.shared.interopprobe

/**
 * 涵蓋各種欄位型別的 data class
 *
 * @property id 資料編號
 * @property count 驗證 64 位元整數的欄位
 * @property position 驗證 32 位元整數的欄位
 * @property isPaid 驗證布林值的欄位
 * @property note 驗證可為 null 的字串的欄位
 * @property optionalCount 驗證可為 null 的整數的欄位
 * @property kind 驗證列舉的欄位
 * @property tags 驗證字串清單的欄位
 */
public data class ProbeRecord(
    val id: String,
    val count: Long,
    val position: Int,
    val isPaid: Boolean,
    val note: String?,
    val optionalCount: Long?,
    val kind: ProbeKind,
    val tags: List<String>,
)

/** 對應到 Swift 的列舉 */
public enum class ProbeKind {
    /** 第一個項目 */
    FIRST,

    /** 第二個項目 */
    SECOND,
}

/** 對應到 Swift 的 sealed 型別 */
public sealed interface ProbeOutcome {

    /** 沒有內容 */
    public data object Empty : ProbeOutcome

    /**
     * 帶有 data class 的清單
     *
     * @property records 載入的資料
     */
    public data class Loaded(val records: List<ProbeRecord>) : ProbeOutcome

    /**
     * 帶有錯誤說明
     *
     * @property message 錯誤的文字內容
     */
    public data class Failed(val message: String) : ProbeOutcome
}

/**
 * 欄位仿照 App 訂單的 data class，用來量測大量資料跨界的成本
 *
 * 金額以十進位文字表示
 *
 * @property id 訂單編號
 * @property customer 客戶名稱
 * @property status 訂單狀態
 * @property currency 商品幣別
 * @property dateMillis 訂單日期的毫秒值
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
 * @property notes 備註
 * @property reconciliationStatus 對帳狀態
 * @property campaignNames 所屬的開團名稱
 * @property paymentReceiptStatus 收款進度
 * @property photoHashes 照片的雜湊
 * @property mergedSourceIds 合併前的訂單編號
 */
public data class ProbeOrder(
    val id: String,
    val customer: String,
    val status: String,
    val currency: String,
    val dateMillis: Long,
    val items: List<ProbeOrderItem>,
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
    val photoHashes: List<String>,
    val mergedSourceIds: List<String>,
)

/**
 * [ProbeOrder] 的品項
 *
 * @property id 品項編號
 * @property name 品項名稱
 * @property quantity 數量
 * @property unitPrice 商品單價的十進位文字
 */
public data class ProbeOrderItem(
    val id: String,
    val name: String,
    val quantity: Int,
    val unitPrice: String,
)

/**
 * 從檔案路徑讀到的內容
 *
 * @property byteCount 讀到的位元組數
 * @property sha256 內容的 SHA-256，小寫十六進位文字
 */
public data class ProbeFile(val byteCount: Long, val sha256: String)
