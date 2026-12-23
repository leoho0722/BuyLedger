package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlin.time.Instant

/** 遷移的進度與發現的問題；清空帳本時保留，連續失敗的次數才不會歸零 */
public class MigrationStateRepository(private val handle: DatabaseHandle) {

    /** [key] 的值；沒有寫入過時為 `null` */
    public suspend fun value(key: MigrationMetaKey): PersistenceResult<String?> = handle.read { database ->
        database.migrationStateQueries.selectValue(key.rawValue).executeAsOneOrNull()
    }

    /** 全部有值的鍵；這個版本不認得的鍵不在裡面 */
    public suspend fun values(): PersistenceResult<Map<MigrationMetaKey, String>> = handle.read { database ->
        val stored = database.migrationStateQueries.selectValues().executeAsList().associate { it.key to it.value_ }
        MigrationMetaKey.entries.mapNotNull { key -> stored[key.rawValue]?.let { key to it } }.toMap()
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

    /** 依序記錄問題；時間以外都相同的問題已經記錄過時略過，重試才不會每次多一份 */
    public suspend fun addIssues(issues: List<MigrationIssue>): PersistenceResult<Unit> =
        handle.write { database -> addIssues(database, issues) }

    /** 全部的問題，依記錄的順序 */
    public suspend fun fetchIssues(): PersistenceResult<List<MigrationIssue>> = handle.read(::fetchIssues)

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

    /** 讀出移開資料庫之後仍要保留的狀態與全部問題 */
    public suspend fun fetchRetainedState(): PersistenceResult<RetainedMigrationState> = handle.read { database ->
        val droppedKeys = MigrationMetaKey.entries.filterNot { it.isKeptWhenMovedAside }.map { it.rawValue }.toSet()
        RetainedMigrationState(
            values = database.migrationStateQueries.selectValues().executeAsList()
                .filterNot { it.key in droppedKeys }
                .associate { it.key to it.value_ },
            issues = fetchIssues(database),
        )
    }

    /** 寫入 [state]，已經有的鍵與問題維持原樣，所以中斷後可以重做 */
    @LedgerLifecycleApi
    public suspend fun insertMissing(state: RetainedMigrationState): PersistenceResult<Unit> =
        handle.write { database ->
            for ((key, value) in state.values) database.migrationStateQueries.insertValueIfMissing(key, value)
            addIssues(database, state.issues)
        }

    private fun addIssues(database: LedgerDatabase, issues: List<MigrationIssue>) {
        val recordedIssues = fetchIssues(database).mapTo(mutableSetOf()) { it.withoutTime() }
        for (issue in issues) {
            if (!recordedIssues.add(issue.withoutTime())) continue
            database.migrationStateQueries.insertIssue(
                createdAt = issue.createdAt.toEpochMilliseconds(),
                code = issue.code,
                entity = issue.entity,
                reference = issue.reference,
                detail = issue.detail,
            )
        }
    }

    private fun fetchIssues(database: LedgerDatabase): List<MigrationIssue> =
        database.migrationStateQueries.selectIssues { _, createdAt, code, entity, reference, detail ->
            MigrationIssue(Instant.fromEpochMilliseconds(createdAt), code, entity, reference, detail)
        }.executeAsList()

    private fun MigrationIssue.withoutTime() = copy(createdAt = Instant.fromEpochMilliseconds(0))
}
