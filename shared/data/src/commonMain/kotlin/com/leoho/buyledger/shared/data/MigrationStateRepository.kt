package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlin.time.Instant

/**
 * 遷移的進度與發現的問題；清空帳本時只移除描述帳本內容的鍵，連續失敗的次數才不會歸零
 *
 * @property handle 共用資料庫連線的擁有者
 */
public class MigrationStateRepository(private val handle: DatabaseHandle) {

    /**
     * 讀取 [key] 的值
     *
     * @param key 要讀取的鍵
     * @return 保存的值；沒有寫入過或已移除時為 `null`
     */
    public suspend fun value(key: MigrationMetaKey): PersistenceResult<String?> = handle.read { database ->
        database.migrationStateQueries.selectValue(key.storedValue).executeAsOneOrNull()
    }

    /**
     * 讀取全部有值的鍵
     *
     * @return 每個鍵的值；這個版本不認得的鍵不在裡面
     */
    public suspend fun values(): PersistenceResult<Map<MigrationMetaKey, String>> = handle.read { database ->
        val stored = database.migrationStateQueries.selectValues().executeAsList().associate { it.key to it.value_ }
        MigrationMetaKey.entries.mapNotNull { key -> stored[key.storedValue]?.let { key to it } }.toMap()
    }

    /**
     * 在同一個交易內執行 [block] 的讀寫；任何一步失敗時整個交易復原
     *
     * @param T [block] 回傳值的型別
     * @param block 在交易內執行的讀寫
     * @return [block] 的回傳值，或失敗原因
     */
    public suspend fun <T> edit(block: MigrationStateEditor.() -> T): PersistenceResult<T> =
        handle.write { database -> MigrationStateEditor(database).block() }

    /**
     * 一次寫入多個值
     *
     * @param values 每個鍵的新值，`null` 代表移除
     * @return 寫入的結果
     */
    public suspend fun update(values: Map<MigrationMetaKey, String?>): PersistenceResult<Unit> = edit {
        for ((key, value) in values) set(key, value)
    }

    /**
     * 依序記錄問題；時間以外都相同的問題已經記錄過時略過，重試才不會每次多一份
     *
     * @param issues 要記錄的問題
     * @return 寫入的結果
     */
    public suspend fun addIssues(issues: List<MigrationIssue>): PersistenceResult<Unit> = edit { addIssues(issues) }

    /**
     * 讀取全部的問題
     *
     * @return 全部的問題，依記錄的順序
     */
    public suspend fun fetchIssues(): PersistenceResult<List<MigrationIssue>> = handle.read { it.selectIssueList() }

    /**
     * 清空帳本，並移除隨帳本清除的鍵 (見 [MigrationMetaKey.isClearedWithLedger]，包含匯入完成的標記)
     *
     * 其餘的遷移狀態與問題都保留；照片檔由照片的清理處理
     *
     * 帳本與這些鍵在同一個交易內清除，所以有完成標記就代表帳本已填入資料
     *
     * @return 清除的結果
     */
    @LedgerLifecycleApi
    public suspend fun clearLedgerTables(): PersistenceResult<Unit> {
        val result = handle.write { database ->
            database.migrationStateQueries.clearLedger()
            MigrationMetaKey.entries.filter { it.isClearedWithLedger }.forEach { key ->
                database.migrationStateQueries.deleteValue(key.storedValue)
            }
        }
        if (result is PersistenceResult.Success) handle.changes.advance()
        return result
    }

    /**
     * 讀出移開資料庫之後仍要保留的狀態與全部問題
     *
     * @return 要寫進新資料庫的遷移狀態
     */
    public suspend fun fetchRetainedState(): PersistenceResult<RetainedMigrationState> = handle.read { database ->
        val droppedKeys = MigrationMetaKey.entries.filterNot { it.isKeptWhenMovedAside }.map { it.storedValue }.toSet()
        RetainedMigrationState(
            values = database.migrationStateQueries.selectValues().executeAsList()
                .filterNot { it.key in droppedKeys }
                .associate { it.key to it.value_ },
            issues = database.selectIssueList(),
        )
    }

    /**
     * 寫入 [state]，已經有的鍵與問題維持原樣，所以中斷後可以重做
     *
     * @param state 從被移開的資料庫讀出的狀態
     * @return 寫入的結果
     */
    @LedgerLifecycleApi
    public suspend fun insertMissing(state: RetainedMigrationState): PersistenceResult<Unit> =
        handle.write { database ->
            for ((key, value) in state.values) database.migrationStateQueries.insertValueIfMissing(key, value)
            MigrationStateEditor(database).addIssues(state.issues)
        }
}

/**
 * 一個交易內的遷移狀態，只在 [MigrationStateRepository.edit] 的區塊內使用
 *
 * @property database 這個交易使用的資料庫
 */
public class MigrationStateEditor internal constructor(private val database: LedgerDatabase) {

    /**
     * 讀取 [key] 的值
     *
     * @param key 要讀取的鍵
     * @return 保存的值；沒有寫入過或已移除時為 `null`
     */
    public fun value(key: MigrationMetaKey): String? =
        database.migrationStateQueries.selectValue(key.storedValue).executeAsOneOrNull()

    /**
     * 覆寫 [key]
     *
     * @param key 要寫入的鍵
     * @param value 新的值，`null` 代表移除
     */
    public fun set(key: MigrationMetaKey, value: String?) {
        if (value == null) {
            database.migrationStateQueries.deleteValue(key.storedValue)
        } else {
            database.migrationStateQueries.upsertValue(key.storedValue, value)
        }
    }

    /**
     * 只在 [key] 沒有值時寫入
     *
     * @param key 要寫入的鍵
     * @param value 要寫入的值
     */
    public fun setIfAbsent(key: MigrationMetaKey, value: String) {
        database.migrationStateQueries.insertValueIfMissing(key.storedValue, value)
    }

    /**
     * [key] 的計數加一；讀不懂的值當成 0
     *
     * @param key 保存次數的鍵
     * @return 加完的次數
     */
    public fun increment(key: MigrationMetaKey): Int {
        // 移開資料庫時會沿用次數，讀不懂時回報失敗會讓之後每一次都失敗
        val count = (value(key)?.toIntOrNull() ?: 0) + 1
        set(key, count.toString())
        return count
    }

    /**
     * 依序記錄問題；時間以外都相同的問題已經記錄過時略過，重試才不會每次多一份
     *
     * @param issues 要記錄的問題
     */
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

    /**
     * 把發現時間換成固定值，供比對兩個問題的其餘欄位
     *
     * @return 發現時間固定為 epoch 起點的複本
     */
    private fun MigrationIssue.withoutTime() = copy(createdAt = Instant.fromEpochMilliseconds(0))
}

/**
 * 讀出全部的問題
 *
 * @return 全部的問題，依記錄的順序
 */
private fun LedgerDatabase.selectIssueList(): List<MigrationIssue> =
    migrationStateQueries.selectIssues { _, createdAt, code, entity, reference, detail ->
        MigrationIssue(Instant.fromEpochMilliseconds(createdAt), code, entity, reference, detail)
    }.executeAsList()
