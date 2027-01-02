package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords

/**
 * 整份帳本的寫入與筆數，供測試寫入種子使用
 *
 * @property handle 共用資料庫連線的擁有者
 */
public class LedgerDatasetRepository(private val handle: DatabaseHandle) {

    /**
     * 讀取帳本的紀錄筆數
     *
     * @return 每一種紀錄的筆數
     */
    public suspend fun countRecords(): PersistenceResult<LedgerRecordCounts> = handle.read { database ->
        database.ledgerMaintenanceQueries.countRecords().executeAsOne().run {
            LedgerRecordCounts(
                categories = categories.toInt(),
                paymentMethods = paymentMethods.toInt(),
                orderSources = orderSources.toInt(),
                reconciliationStatuses = reconciliationStatuses.toInt(),
                feeItems = feeItems.toInt(),
                campaigns = campaigns.toInt(),
                reminderLinks = reminderLinks.toInt(),
                orders = orders.toInt(),
            )
        }
    }

    /**
     * 在一個交易內寫入 [dataset]；帳本要是空的，照片檔要先放好
     *
     * @param dataset 要寫入的整份帳本
     * @return 寫入的結果；失敗時帶失敗原因與寫不進去的位置
     */
    @LedgerLifecycleApi
    public suspend fun insertAll(dataset: LedgerDataset): InsertDatasetResult {
        var current: DatasetPosition? = null

        fun <T> insertEach(
            entity: DatasetEntity,
            records: List<T>,
            insert: (T) -> Unit,
        ) {
            records.forEachIndexed { index, record ->
                current = DatasetPosition(entity, index)
                insert(record)
            }
        }

        val result = handle.write { database ->
            val lookups = LookupRecords(database)
            val campaigns = CampaignRecords(database)
            val orders = OrderRecords(database)
            insertEach(DatasetEntity.CATEGORY, dataset.categories, lookups::insertCategory)
            insertEach(DatasetEntity.PAYMENT_METHOD, dataset.paymentMethods, lookups::insert)
            insertEach(DatasetEntity.ORDER_SOURCE, dataset.orderSources, lookups::insert)
            insertEach(
                DatasetEntity.RECONCILIATION_STATUS,
                dataset.reconciliationStatuses,
                lookups::insertReconciliationStatus,
            )
            insertEach(DatasetEntity.FEE_ITEM, dataset.feeItems, lookups::insert)
            insertEach(DatasetEntity.CAMPAIGN, dataset.campaigns, campaigns::insert)
            insertEach(DatasetEntity.CAMPAIGN_REMINDER_LINK, dataset.reminderLinks, campaigns::insert)
            insertEach(DatasetEntity.ORDER, dataset.orders, orders::insert)
            current = null
        }
        return when (result) {
            is PersistenceResult.Success -> {
                handle.changes.advance()
                InsertDatasetResult.Inserted
            }

            is PersistenceResult.Failure -> InsertDatasetResult.Failed(current, result.failure)
        }
    }
}

/**
 * 帳本每一種紀錄的筆數
 *
 * @property categories 商品類別的筆數
 * @property paymentMethods 付款方式的筆數
 * @property orderSources 訂單來源的筆數
 * @property reconciliationStatuses 對帳狀態的筆數
 * @property feeItems 費用項目的筆數
 * @property campaigns 開團的筆數
 * @property reminderLinks 開團提醒的筆數
 * @property orders 訂單的筆數
 */
public data class LedgerRecordCounts(
    val categories: Int,
    val paymentMethods: Int,
    val orderSources: Int,
    val reconciliationStatuses: Int,
    val feeItems: Int,
    val campaigns: Int,
    val reminderLinks: Int,
    val orders: Int,
) {

    /** 全部紀錄的筆數 */
    public val total: Int
        get() = categories + paymentMethods + orderSources + reconciliationStatuses + feeItems + campaigns +
            reminderLinks + orders
}

/** [LedgerDatasetRepository.insertAll] 的結果 */
public sealed interface InsertDatasetResult {

    /** 全部寫入 */
    public data object Inserted : InsertDatasetResult

    /**
     * 寫入失敗，沒有寫入任何資料
     *
     * @property position 寫不進去的那一筆；失敗無法歸到某一筆時 (例如資料庫沒有開啟、提交交易失敗) 為 `null`
     * @property failure 失敗的原因
     */
    public data class Failed(val position: DatasetPosition?, val failure: PersistenceFailure) : InsertDatasetResult
}

/**
 * 一筆紀錄在 [LedgerDataset] 的位置
 *
 * @property entity 紀錄的種類
 * @property index 在該種紀錄的清單裡的索引，從 0 開始
 */
public data class DatasetPosition(val entity: DatasetEntity, val index: Int)
