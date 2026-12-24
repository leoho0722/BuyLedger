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

    /** 在同一個交易內執行 [block] 的讀寫；任何一步失敗時整個交易復原 */
    public suspend fun <T> edit(block: MigrationStateEditor.() -> T): PersistenceResult<T> =
        handle.write { database -> MigrationStateEditor(database).block() }

    /** 一次寫入多個值，`null` 代表移除 */
    public suspend fun update(values: Map<MigrationMetaKey, String?>): PersistenceResult<Unit> = edit {
        for ((key, value) in values) set(key, value)
    }

    /** 依序記錄問題；時間以外都相同的問題已經記錄過時略過，重試才不會每次多一份 */
    public suspend fun addIssues(issues: List<MigrationIssue>): PersistenceResult<Unit> = edit { addIssues(issues) }

    /** 全部的問題，依記錄的順序 */
    public suspend fun fetchIssues(): PersistenceResult<List<MigrationIssue>> = handle.read { it.selectIssueList() }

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
            issues = database.selectIssueList(),
        )
    }

    /** 寫入 [state]，已經有的鍵與問題維持原樣，所以中斷後可以重做 */
    @LedgerLifecycleApi
    public suspend fun insertMissing(state: RetainedMigrationState): PersistenceResult<Unit> =
        handle.write { database ->
            for ((key, value) in state.values) database.migrationStateQueries.insertValueIfMissing(key, value)
            MigrationStateEditor(database).addIssues(state.issues)
        }
}

/** 一個交易內的遷移狀態，只在 [MigrationStateRepository.edit] 的區塊內使用 */
public class MigrationStateEditor internal constructor(private val database: LedgerDatabase) {

    /** [key] 的值；沒有寫入過時為 `null` */
    public fun value(key: MigrationMetaKey): String? =
        database.migrationStateQueries.selectValue(key.rawValue).executeAsOneOrNull()

    /** 覆寫 [key]，`null` 代表移除 */
    public fun set(key: MigrationMetaKey, value: String?) {
        if (value == null) {
            database.migrationStateQueries.deleteValue(key.rawValue)
        } else {
            database.migrationStateQueries.upsertValue(key.rawValue, value)
        }
    }

    /** 只在 [key] 沒有值時寫入 */
    public fun setIfAbsent(key: MigrationMetaKey, value: String) {
        database.migrationStateQueries.insertValueIfMissing(key.rawValue, value)
    }

    /** [key] 的計數加一，回傳加完的次數；讀不懂的值當成 0 */
    public fun increment(key: MigrationMetaKey): Int {
        // 移開資料庫時會沿用次數，讀不懂時回報失敗會讓之後每一次都失敗
        val count = (value(key)?.toIntOrNull() ?: 0) + 1
        set(key, count.toString())
        return count
    }

    /** 依序記錄問題；時間以外都相同的問題已經記錄過時略過，重試才不會每次多一份 */
    public fun addIssues(issues: List<MigrationIssue>) {
        if (issues.isEmpty()) return
        val recordedIssues = database.selectIssueList().mapTo(mutableSetOf()) { it.withoutTime() }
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

    private fun MigrationIssue.withoutTime() = copy(createdAt = Instant.fromEpochMilliseconds(0))
}

private fun LedgerDatabase.selectIssueList(): List<MigrationIssue> =
    migrationStateQueries.selectIssues { _, createdAt, code, entity, reference, detail ->
        MigrationIssue(Instant.fromEpochMilliseconds(createdAt), code, entity, reference, detail)
    }.executeAsList()
