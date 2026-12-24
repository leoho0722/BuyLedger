package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.checksum.DatasetEntity
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.checksum.lines

/** 某一刻的帳本內容，讀出之後不隨資料庫改變；只在記憶體中，不需要釋放 */
public class LedgerSnapshot internal constructor(internal val dataset: LedgerDataset) {

    private val ordersById by lazy { dataset.orders.associateBy { it.id } }

    private val linesByRecord by lazy { dataset.lines().groupBy { it.entity to it.key } }

    /** 訂單的筆數 */
    public val orderCount: Int
        get() = dataset.orders.size

    /** 全部開團 */
    public val campaigns: List<RawCampaign> by lazy { dataset.campaigns.map { it.toRawCampaign() } }

    /** 全部行事曆提醒，同一個開團可以有多筆 */
    public val reminderLinks: List<RawReminderLink> by lazy { dataset.reminderLinks.map { it.toRawReminderLink() } }

    /** 全部商品類別的名稱 */
    public val categories: List<String>
        get() = dataset.categories

    /** 全部對帳狀態的名稱 */
    public val reconciliationStatuses: List<String>
        get() = dataset.reconciliationStatuses

    /** 全部付款方式 */
    public val paymentMethods: List<RawPaymentMethod> by lazy {
        dataset.paymentMethods.map { it.toRawPaymentMethod() }
    }

    /** 全部費用項目 */
    public val feeItems: List<RawFeeItem> by lazy { dataset.feeItems.map { it.toRawFeeItem() } }

    /** 全部訂單來源 */
    public val orderSources: List<RawOrderSource> by lazy { dataset.orderSources.map { it.toRawOrderSource() } }

    /** 編號在 [ids] 的訂單，依 [ids] 的順序，不含照片；不存在的略過 */
    public fun orders(ids: List<String>): List<RawOrder> = ids.mapNotNull { ordersById[it]?.toRawOrder() }

    /** 訂單各張照片的雜湊，依照片的順序；沒有這筆訂單時是空清單 */
    public fun photoHashes(orderId: String): List<String> = ordersById[orderId]?.photos.orEmpty().map { it.sha256 }

    /**
     * 鍵相同的每一筆紀錄的逐欄位雜湊，用來找出兩邊哪些欄位不同
     *
     * @param entity 紀錄的種類，寫法同 [RawRecordHash.entity]；不認得時回傳空清單
     * @param key 紀錄的鍵，寫法同 [RawRecordHash.key]
     */
    public fun fieldHashes(entity: String, key: String): List<RawRecordFields> {
        val datasetEntity = DatasetEntity.entries.firstOrNull { it.rawValue == entity } ?: return emptyList()
        return linesByRecord[datasetEntity to key].orEmpty().map { line ->
            RawRecordFields(line.fields.hashes().map { (name, hash) -> RawFieldHash(name, hash) })
        }
    }
}

/**
 * 一筆紀錄的逐欄位雜湊
 *
 * @property fields 依序列化的固定順序
 */
public data class RawRecordFields(val fields: List<RawFieldHash>)

/**
 * 一個欄位的雜湊
 *
 * @property name 欄位名稱
 * @property sha256 欄位的值在資料集中那一段 JSON 的 SHA-256
 */
public data class RawFieldHash(val name: String, val sha256: String)
