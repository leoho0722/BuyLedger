package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.LedgerRecordCounts
import com.leoho.buyledger.shared.data.checksum.DatasetEntity
import com.leoho.buyledger.shared.data.checksum.DatasetReport

/** [entityCountsJson] 寫出的其中一種紀錄：名稱與筆數 */
private val entityCountPattern = Regex(""""(\w+)":(\d+)""")

/**
 * 每一種紀錄的筆數，寫成 JSON；鍵只有固定的英文名稱，不需要跳脫
 *
 * @return 以紀錄種類名稱為鍵、筆數為值的 JSON 物件
 */
internal fun DatasetReport.entityCountsJson(): String =
    entities.joinToString(",", prefix = "{", postfix = "}") { "\"${it.entity.storedValue}\":${it.recordCount}" }

/**
 * 讀出 [entityCountsJson] 寫下的筆數
 *
 * @param json 保存在遷移狀態的內容
 * @return 每一種紀錄的筆數；少了任何一種或讀不懂時為 `null`，不以 0 代替
 */
internal fun parseEntityCounts(json: String): LedgerRecordCounts? {
    val counts = entityCountPattern.findAll(json).associate { match ->
        val (name, count) = match.destructured
        name to count.toIntOrNull()
    }
    if (DatasetEntity.entries.any { counts[it.storedValue] == null }) return null
    fun count(entity: DatasetEntity): Int = checkNotNull(counts[entity.storedValue])
    return LedgerRecordCounts(
        categories = count(DatasetEntity.CATEGORY),
        paymentMethods = count(DatasetEntity.PAYMENT_METHOD),
        orderSources = count(DatasetEntity.ORDER_SOURCE),
        reconciliationStatuses = count(DatasetEntity.RECONCILIATION_STATUS),
        feeItems = count(DatasetEntity.FEE_ITEM),
        campaigns = count(DatasetEntity.CAMPAIGN),
        reminderLinks = count(DatasetEntity.CAMPAIGN_REMINDER_LINK),
        orders = count(DatasetEntity.ORDER),
    )
}
