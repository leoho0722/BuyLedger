package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.checksum.DatasetEntity
import com.leoho.buyledger.shared.data.checksum.DatasetReport

/**
 * 列出兩邊不同的地方：整體、每一種紀錄、每一筆紀錄與毀損的照片；只在 checksum 不同時使用
 *
 * @param report 寫入之後從共用資料庫讀出的內容
 * @return 每個不同之處一個問題；第一個固定是兩邊整體的 checksum
 */
internal fun ImportSource.differences(report: DatasetReport): List<MigrationFinding> = buildList {
    add(mismatch(detail = "source=$checksum shared=${report.checksum}"))

    val sharedEntities = report.entities.associateBy { it.entity.storedValue }
    for (source in entities) {
        val shared = sharedEntities[source.entity]
        if (shared?.checksum == source.checksum) continue
        add(
            mismatch(
                entity = source.entity,
                detail = "source=${source.recordCount}/${source.checksum} " +
                    "shared=${shared?.recordCount}/${shared?.checksum}",
            ),
        )
    }

    val corruptedOrderIds = report.corruptedPhotos.map { it.orderId }.toSet()
    report.corruptedPhotos.forEach {
        add(mismatch(DatasetEntity.ORDER.storedValue, it.orderId, detail = "corruptedPhoto ${it.sha256}"))
    }

    val sourceRecords = groupRecords(records.map { Record(it.entity, it.key, it.sha256) })
    val sharedRecords = groupRecords(report.records.map { Record(it.entity.storedValue, it.key, it.sha256) })
    for ((id, source) in sourceRecords) {
        val shared = sharedRecords[id]
        when {
            // 照片毀損的訂單沒有雜湊，已經在上面列出
            id.entity == DatasetEntity.ORDER.storedValue && id.key in corruptedOrderIds -> continue

            shared == null -> add(mismatch(id.entity, source.reference, detail = "missing"))

            shared.hashes != source.hashes -> add(mismatch(id.entity, source.reference, detail = "different"))
        }
    }
    for ((id, shared) in sharedRecords) {
        if (id !in sourceRecords) add(mismatch(id.entity, shared.reference, detail = "unexpected"))
    }
}

/**
 * 問題裡指出一筆紀錄的寫法
 *
 * 主檔的 [key] 是名稱，不可以寫出，改用在同一種紀錄裡的位置
 *
 * @param entity 紀錄的種類；認不得的種類是 `null`，和主檔一樣處理
 * @param key 訂單、開團與提醒的編號；主檔的值不使用
 * @param index 在同一種紀錄裡的位置，從 0 開始
 * @return 訂單、開團與提醒是 [key]，其他是 `#<位置>` (從 1 開始)
 */
internal fun reference(
    entity: DatasetEntity?,
    key: String,
    index: Int,
): String = when (entity) {
    DatasetEntity.CAMPAIGN, DatasetEntity.CAMPAIGN_REMINDER_LINK, DatasetEntity.ORDER -> key
    else -> "#${index + 1}"
}

/**
 * 組出一個兩邊內容不同的問題
 *
 * @param entity 紀錄的種類；整體的比對是空字串
 * @param reference 紀錄的編號或位置；不指特定紀錄時是空字串
 * @param detail 兩邊的筆數與 checksum、毀損照片的雜湊，或差異的種類
 * @return 代碼是 [SharedFindingCode.CHECKSUM_MISMATCH] 的問題
 */
private fun mismatch(
    entity: String = "",
    reference: String = "",
    detail: String,
) = MigrationFinding(SharedFindingCode.CHECKSUM_MISMATCH.code, entity, reference, detail)

/**
 * 比對用的一筆紀錄，平台與共用資料庫的內容都轉成這個型別
 *
 * @property entity 紀錄的種類名稱
 * @property key 訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
 * @property sha256 這一筆內容的雜湊
 */
private data class Record(
    val entity: String,
    val key: String,
    val sha256: String,
)

/**
 * 兩邊紀錄互相對應的鍵
 *
 * @property entity 紀錄的種類名稱
 * @property key 紀錄在同一種類裡的編號或名稱
 */
private data class RecordId(val entity: String, val key: String)

/**
 * 編號相同的紀錄，資料表不限制的提醒連結可能不只一筆
 *
 * @property reference 問題裡指出這組紀錄的寫法
 * @property hashes 各筆的雜湊，已排序
 */
private class RecordGroup(val reference: String, val hashes: List<String>)

/**
 * 把一邊的紀錄依種類與編號分組
 *
 * @param records 一邊的全部紀錄；同一種紀錄的順序決定問題裡的位置
 * @return 以種類與編號為鍵的各組紀錄；位置取組內第一筆
 */
private fun groupRecords(records: List<Record>): Map<RecordId, RecordGroup> = records
    .groupBy { it.entity }
    .flatMap { (rawEntity, entityRecords) ->
        val entity = DatasetEntity.entries.firstOrNull { it.storedValue == rawEntity }
        entityRecords.withIndex().groupBy { it.value.key }.map { (key, group) ->
            RecordId(rawEntity, key) to
                RecordGroup(reference(entity, key, group.first().index), group.map { it.value.sha256 }.sorted())
        }
    }.toMap()
