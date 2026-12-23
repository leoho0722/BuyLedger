package com.leoho.buyledger.shared.data.checksum

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.RawValueEnum
import com.leoho.buyledger.shared.data.PersistenceFailure

/** 帳本的紀錄種類，依寫進資料集的順序排列 */
public enum class DatasetEntity(override val rawValue: String) : RawValueEnum {
    CATEGORY("category"),
    PAYMENT_METHOD("paymentMethod"),
    ORDER_SOURCE("orderSource"),
    RECONCILIATION_STATUS("reconciliationStatus"),
    FEE_ITEM("feeItem"),
    CAMPAIGN("campaign"),
    CAMPAIGN_REMINDER_LINK("campaignReminderLink"),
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
 * @property key 訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
 * @property sha256 這一筆在資料集中那一行的 SHA-256，不含換行
 */
public data class RecordHash(
    val entity: DatasetEntity,
    val key: String,
    val sha256: String,
)

/** 一種幣別的訂單筆數與金額合計 */
public data class CurrencyTotal(
    val currency: CurrencyCode,
    val orderCount: Int,
    val chargedAmount: BigDecimal,
    val itemCost: BigDecimal,
)
