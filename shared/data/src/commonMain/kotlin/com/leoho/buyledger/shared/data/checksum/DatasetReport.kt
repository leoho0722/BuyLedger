package com.leoho.buyledger.shared.data.checksum

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.StoredValueEnum
import com.leoho.buyledger.shared.data.PersistenceFailure

/**
 * 帳本的紀錄種類，依寫進資料集的順序排列
 *
 * @property storedValue 種類的名稱，交給平台的報告與對照檔使用
 */
public enum class DatasetEntity(override val storedValue: String) : StoredValueEnum {

    /** 商品類別 */
    CATEGORY("category"),

    /** 付款方式 */
    PAYMENT_METHOD("paymentMethod"),

    /** 訂單來源 */
    ORDER_SOURCE("orderSource"),

    /** 對帳狀態 */
    RECONCILIATION_STATUS("reconciliationStatus"),

    /** 費用項目 */
    FEE_ITEM("feeItem"),

    /** 開團 */
    CAMPAIGN("campaign"),

    /** 開團的行事曆提醒 */
    CAMPAIGN_REMINDER_LINK("campaignReminderLink"),

    /** 訂單 */
    ORDER("order"),
}

/**
 * 整個帳本的 checksum，以及找出哪幾筆不同所需要的內容
 *
 * @property checksum 整個帳本的 checksum；有照片毀損時為 `null`
 * @property entities 每一種紀錄的筆數與 checksum，依 [DatasetEntity] 的順序，沒有紀錄的種類也列出
 * @property records 每一筆紀錄的雜湊；不含照片毀損的訂單
 * @property controlTotals 依幣別的筆數與金額合計，只用來協助找出原因，不影響 checksum
 * @property corruptedPhotos 照片檔不在或內容不符的訂單與照片，全部列出
 */
public data class DatasetReport(
    val checksum: String?,
    val entities: List<EntityChecksum>,
    val records: List<RecordHash>,
    val controlTotals: List<CurrencyTotal>,
    val corruptedPhotos: List<PersistenceFailure.PhotoCorruption>,
)

/**
 * 一種紀錄的筆數與 checksum
 *
 * @property entity 紀錄種類
 * @property recordCount 筆數，包含照片毀損的訂單
 * @property checksum 有照片毀損時，訂單的 checksum 為 `null`
 */
public data class EntityChecksum(
    val entity: DatasetEntity,
    val recordCount: Int,
    val checksum: String?,
)

/**
 * 一筆紀錄的雜湊
 *
 * @property entity 紀錄種類
 * @property key 訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
 * @property sha256 這一筆在資料集中那一行的 SHA-256，不含換行
 */
public data class RecordHash(
    val entity: DatasetEntity,
    val key: String,
    val sha256: String,
)

/**
 * 一種幣別的訂單筆數與金額合計
 *
 * @property currency 訂單的商品幣別
 * @property orderCount 訂單筆數
 * @property chargedAmount 向客戶收取金額的合計，單位是新台幣
 * @property itemCost 商品成本的合計，單位是新台幣
 */
public data class CurrencyTotal(
    val currency: CurrencyCode,
    val orderCount: Int,
    val chargedAmount: BigDecimal,
    val itemCost: BigDecimal,
)
