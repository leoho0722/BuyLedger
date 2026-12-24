package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.checksum.DatasetEntity
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords

/** 整份帳本的寫入與筆數，供匯入使用 */
public class LedgerDatasetRepository(private val handle: DatabaseHandle) {

    /** 每一種紀錄的筆數 */
    public suspend fun countRecords(): PersistenceResult<LedgerRecordCounts> = handle.read { database ->
        database.migrationStateQueries.countRecords().executeAsOne().run {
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

    /** 在一個交易內寫入 [dataset]；帳本要是空的，照片檔要先放好 */
    @LedgerLifecycleApi
    public suspend fun insertAll(dataset: LedgerDataset): InsertDatasetResult {
        var current: DatasetPosition? = null

        fun <T> insertEach(entity: DatasetEntity, records: List<T>, insert: (T) -> Unit) {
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
            is PersistenceResult.Success -> InsertDatasetResult.Inserted
            is PersistenceResult.Failure -> InsertDatasetResult.Failed(current, result.failure)
        }
    }
}

/** 帳本每一種紀錄的筆數 */
public data class LedgerRecordCounts(
    val categories: Int,
    val paymentMethods: Int,
    val orderSources: Int,
    val reconciliationStatuses: Int,
    val feeItems: Int,
    val campaigns: Int,
    val reminderLinks: Int,
    val orders: Int,
)

/** [LedgerDatasetRepository.insertAll] 的結果 */
public sealed interface InsertDatasetResult {

    /** 全部寫入 */
    public data object Inserted : InsertDatasetResult

    /**
     * 寫入失敗，沒有寫入任何資料
     *
     * @property position 寫不進去的那一筆；提交整個交易才失敗時是 `null`
     */
    public data class Failed(
        val position: DatasetPosition?,
        val failure: PersistenceFailure,
    ) : InsertDatasetResult
}

/**
 * 一筆紀錄在 [LedgerDataset] 的位置
 *
 * @property index 在該種紀錄的清單裡的索引，從 0 開始
 */
public data class DatasetPosition(val entity: DatasetEntity, val index: Int)
