package com.leoho.buyledger.shared.data

import kotlin.time.Instant

/** 遷移的進度與發現的問題；清空帳本時保留，連續失敗的次數才不會歸零 */
public class MigrationStateRepository(private val handle: DatabaseHandle) {

    /** [key] 的值；沒有寫入過時為 `null` */
    public suspend fun value(key: MigrationMetaKey): PersistenceResult<String?> = handle.read { database ->
        database.migrationStateQueries.selectValue(key.rawValue).executeAsOneOrNull()
    }

    /** 一次寫入多個值，`null` 代表移除 */
    public suspend fun update(values: Map<MigrationMetaKey, String?>): PersistenceResult<Unit> =
        handle.write { database ->
            for ((key, value) in values) {
                if (value == null) {
                    database.migrationStateQueries.deleteValue(key.rawValue)
                } else {
                    database.migrationStateQueries.upsertValue(key.rawValue, value)
                }
            }
        }

    /** 記錄一個問題 */
    public suspend fun addIssue(issue: MigrationIssue): PersistenceResult<Unit> = handle.write { database ->
        database.migrationStateQueries.insertIssue(
            createdAt = issue.createdAt.toEpochMilliseconds(),
            code = issue.code,
            entity = issue.entity,
            reference = issue.reference,
            detail = issue.detail,
        )
    }

    /** 全部的問題，依記錄的順序 */
    public suspend fun fetchIssues(): PersistenceResult<List<MigrationIssue>> = handle.read { database ->
        database.migrationStateQueries.selectIssues { createdAt, code, entity, reference, detail ->
            MigrationIssue(Instant.fromEpochMilliseconds(createdAt), code, entity, reference, detail)
        }.executeAsList()
    }

    /**
     * 清空帳本與匯入完成的標記，其餘的遷移狀態與問題都保留；照片檔由照片的清理處理
     *
     * 兩者在同一個交易內清除，所以有完成標記就代表帳本已填入資料
     */
    @LedgerLifecycleApi
    public suspend fun clearLedgerTables(): PersistenceResult<Unit> = handle.write { database ->
        database.migrationStateQueries.clearLedger()
        MigrationMetaKey.entries.filter { it.isClearedWithLedger }.forEach { key ->
            database.migrationStateQueries.deleteValue(key.rawValue)
        }
    }
}
