package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import kotlin.time.Clock

/**
 * 影子期的紀錄：寫入、比對與公式對照的次數和差異；資料庫沒有開啟時每個操作都回傳 `false`
 *
 * @param handle 共用資料庫的連線
 * @property clock 問題紀錄、影子期開始與最近一次檢查時間的來源
 */
public class ShadowJournal internal constructor(
    handle: DatabaseHandle,
    private val clock: Clock,
) {

    /** 遷移狀態與問題的讀寫 */
    private val state = MigrationStateRepository(handle)

    /**
     * 第一次開始重做寫入時記下時間；已經有值時不改
     *
     * @return 是否已寫入；已經有值而沒有改動時也是 `true`
     */
    public suspend fun recordStart(): Boolean =
        state.edit { setIfAbsent(MigrationMetaKey.SHADOW_STARTED_AT, now()) }.isSuccess

    /**
     * 一次重做的寫入：次數加一，結果不同或不明時連同問題一起記錄
     *
     * @param finding 結果不同或不明時的問題；`null` 代表只加次數
     * @return 是否已寫入
     */
    public suspend fun recordWrite(finding: MigrationFinding?): Boolean {
        val issues = listOfNotNull(finding).toIssues(clock)
        return state.edit {
            increment(MigrationMetaKey.SHADOW_WRITE_COUNT)
            addIssues(issues)
        }.isSuccess
    }

    /**
     * 一次比對的結果與差異，同一個交易
     *
     * [outcome] 需要重建時一併把帳本標記為待重建
     *
     * @param outcome 比對的結果
     * @param findings 比對出的差異；沒有時是空清單
     * @return 是否已寫入
     */
    public suspend fun recordComparison(outcome: ComparisonOutcome, findings: List<MigrationFinding>): Boolean {
        val issues = findings.toIssues(clock)
        return state.edit {
            increment(MigrationMetaKey.SHADOW_CHECK_COUNT)
            outcome.extraCounter?.let { increment(it) }
            if (outcome.isRebuildRequired) {
                val importCompletedAt = value(MigrationMetaKey.IMPORT_COMPLETED_AT).orEmpty()
                set(MigrationMetaKey.SHADOW_REBUILD_PENDING, importCompletedAt)
            }
            set(MigrationMetaKey.SHADOW_LAST_CHECK_AT, now())
            set(MigrationMetaKey.SHADOW_LAST_CHECK_RESULT, outcome.code)
            addIssues(issues)
        }.isSuccess
    }

    /**
     * 一次公式對照；有任何不同時不符次數加一
     *
     * @param findings 不同的項目；全部相同時是空清單
     * @return 是否已寫入
     */
    public suspend fun recordFormulaCheck(findings: List<MigrationFinding>): Boolean {
        val issues = findings.toIssues(clock)
        return state.edit {
            increment(MigrationMetaKey.FORMULA_CHECK_COUNT)
            if (issues.isNotEmpty()) increment(MigrationMetaKey.FORMULA_MISMATCH_COUNT)
            set(MigrationMetaKey.FORMULA_LAST_CHECK_AT, now())
            addIssues(issues)
        }.isSuccess
    }

    /**
     * 讀取目前的時間
     *
     * @return epoch 毫秒的字串
     */
    private fun now(): String = clock.now().toEpochMilliseconds().toString()
}

/**
 * 建立 [ShadowJournal]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫的連線
 * @param clock 問題紀錄、影子期開始與最近一次檢查時間的來源
 * @return 新的 [ShadowJournal]
 */
public fun makeShadowJournal(handle: DatabaseHandle, clock: Clock): ShadowJournal = ShadowJournal(handle, clock)

/**
 * 一次比對的結果；每一種結果決定要加哪個次數、要不要重建，呼叫端不能組出矛盾的組合
 *
 * 比對次數每一種結果都加一
 *
 * @property code 寫進遷移狀態的代碼
 * @property extraCounter 比對次數之外要加一的次數
 * @property isRebuildRequired 是否標記帳本待重建
 */
public enum class ComparisonOutcome(
    internal val code: String,
    internal val extraCounter: MigrationMetaKey?,
    internal val isRebuildRequired: Boolean,
) {

    /** 兩邊相同 */
    MATCHED("matched", extraCounter = null, isRebuildRequired = false),

    /** 資料相同，但寫入或讀取的結果不同 */
    RESULT_MISMATCHED("resultMismatched", MigrationMetaKey.SHADOW_MISMATCH_COUNT, isRebuildRequired = false),

    /** 資料不同 */
    MISMATCHED("mismatched", MigrationMetaKey.SHADOW_MISMATCH_COUNT, isRebuildRequired = true),

    /** 有寫入沒有重做到 */
    QUEUE_LOST("queueLost", MigrationMetaKey.SHADOW_QUEUE_LOST_COUNT, isRebuildRequired = true),

    /** 平台資料庫沒有訂單而共用資料庫有 */
    LEGACY_STORE_EMPTY("legacyStoreEmpty", extraCounter = null, isRebuildRequired = false),
}
