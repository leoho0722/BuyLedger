package com.leoho.buyledger.shared.interopprobe

/** 涵蓋各種欄位型別的 data class */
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
public enum class ProbeKind { FIRST, SECOND }

/** 對應到 Swift 的 sealed 型別 */
public sealed interface ProbeOutcome {

    /** 沒有內容 */
    public data object Empty : ProbeOutcome

    /** 帶有 data class 的清單 */
    public data class Loaded(val records: List<ProbeRecord>) : ProbeOutcome

    /** 帶有錯誤說明 */
    public data class Failed(val message: String) : ProbeOutcome
}

/** 欄位數與 App 的訂單相同的 data class，用來量測大量資料跨界的成本 */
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

/** [ProbeOrder] 的品項 */
public data class ProbeOrderItem(val id: String, val name: String, val quantity: Int, val unitPrice: String)

/** 從檔案路徑讀到的內容 */
public data class ProbeFile(val byteCount: Long, val sha256: String)
