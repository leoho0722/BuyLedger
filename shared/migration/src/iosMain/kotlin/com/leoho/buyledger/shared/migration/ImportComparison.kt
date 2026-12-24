package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.checksum.DatasetEntity
import com.leoho.buyledger.shared.data.checksum.DatasetReport

/** 列出兩邊不同的地方：整體、每一種紀錄、每一筆紀錄與毀損的照片；只在 checksum 不同時使用 */
internal fun ImportSource.differences(report: DatasetReport): List<MigrationFinding> = buildList {
    add(mismatch(detail = "source=$checksum shared=${report.checksum}"))

    val sharedEntities = report.entities.associateBy { it.entity.rawValue }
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
        add(mismatch(DatasetEntity.ORDER.rawValue, it.orderId, detail = "corruptedPhoto ${it.sha256}"))
    }

    val sourceRecords = groupRecords(records.map { Record(it.entity, it.key, it.sha256) })
    val sharedRecords = groupRecords(report.records.map { Record(it.entity.rawValue, it.key, it.sha256) })
    for ((id, source) in sourceRecords) {
        val shared = sharedRecords[id]
        when {
            // 照片毀損的訂單沒有雜湊，已經在上面列出
            id.entity == DatasetEntity.ORDER.rawValue && id.key in corruptedOrderIds -> continue
            shared == null -> add(mismatch(id.entity, source.reference, detail = "missing"))
            shared.hashes != source.hashes -> add(mismatch(id.entity, source.reference, detail = "different"))
        }
    }
    for ((id, shared) in sharedRecords) {
        if (id !in sourceRecords) add(mismatch(id.entity, shared.reference, detail = "unexpected"))
    }
}

/** 問題裡指出一筆紀錄的寫法；主檔的 [key] 是名稱，不可以寫出，改用在同一種紀錄裡的位置 */
internal fun reference(entity: DatasetEntity?, key: String, index: Int): String = when (entity) {
    DatasetEntity.CAMPAIGN, DatasetEntity.CAMPAIGN_REMINDER_LINK, DatasetEntity.ORDER -> key
    else -> "#${index + 1}"
}

private fun mismatch(entity: String = "", reference: String = "", detail: String) =
    MigrationFinding(SharedFindingCode.CHECKSUM_MISMATCH.code, entity, reference, detail)

private data class Record(val entity: String, val key: String, val sha256: String)

private data class RecordId(val entity: String, val key: String)

/** 編號相同的紀錄，資料表不限制的提醒連結可能不只一筆 */
private class RecordGroup(val reference: String, val hashes: List<String>)

private fun groupRecords(records: List<Record>): Map<RecordId, RecordGroup> =
    records.groupBy { it.entity }.flatMap { (rawEntity, entityRecords) ->
        val entity = DatasetEntity.entries.firstOrNull { it.rawValue == rawEntity }
        entityRecords.withIndex().groupBy { it.value.key }.map { (key, group) ->
            RecordId(rawEntity, key) to
                RecordGroup(reference(entity, key, group.first().index), group.map { it.value.sha256 }.sorted())
        }
    }.toMap()
