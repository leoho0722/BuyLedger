package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateEditor
import com.leoho.buyledger.shared.data.MigrationStateRepository
import kotlin.time.Clock

/**
 * 改變主要來源的紀錄：切換前的比對、切換與平台資料庫的退役、改回以平台資料庫為主；
 * 資料庫沒有開啟時每個操作都回傳 `false`
 *
 * @param handle 共用資料庫的連線
 * @property clock 問題紀錄與比對時間的來源
 */
public class PrimarySwitchJournal internal constructor(handle: DatabaseHandle, private val clock: Clock) {

    /** 遷移狀態與問題的讀寫 */
    private val state = MigrationStateRepository(handle)

    /**
     * 切換前一次比對的結果與差異，同一個交易
     *
     * [outcome] 需要重建時一併把帳本標記為待重建
     *
     * @param outcome 比對的結果
     * @param findings 比對出的差異；沒有時是空清單
     * @return 是否已寫入
     */
    public suspend fun recordComparison(outcome: ComparisonOutcome, findings: List<MigrationFinding>): Boolean {
        val issues = findings.toIssues(clock)
        return state
            .edit {
                if (outcome.isRebuildRequired) {
                    val importCompletedAt = value(MigrationMetaKey.IMPORT_COMPLETED_AT).orEmpty()
                    set(MigrationMetaKey.SHADOW_REBUILD_PENDING, importCompletedAt)
                }
                set(MigrationMetaKey.SHADOW_LAST_CHECK_AT, clock.now().toEpochMilliseconds().toString())
                set(MigrationMetaKey.SHADOW_LAST_CHECK_RESULT, outcome.code)
                addIssues(issues)
            }.isSuccess
    }

    /**
     * 記下切換與退役並清除沒有完成的寫回，同一個交易；中斷後可以重做
     *
     * 記錄的切換時間相同或較新時保留原本的時間與 checksum。退役的三個時間以 [retirement] 為準整組改寫，
     * 之前版本的統計只用來算出 [retirement]，一起刪除
     *
     * @param switchedAtEpochMillis 狀態檔記錄的切換時間
     * @param checksum 切換當時的資料集 checksum；補寫時不知道，為 `null`
     * @param retirement 狀態檔記錄的退役時間；平台資料庫還沒有退役時為 `null`，不改動原本的紀錄
     * @param findings 退役時要記錄的問題；沒有時是空清單
     * @return 是否已寫入；帳本還沒有填入資料時不寫入，為 `false`
     */
    public suspend fun recordSwitch(
        switchedAtEpochMillis: Long,
        checksum: String?,
        retirement: LegacyStoreRetirement?,
        findings: List<MigrationFinding>,
    ): Boolean {
        val issues = findings.toIssues(clock)
        return state
            .edit {
                if (completionMarkerKeys.none { value(it) != null }) return@edit false
                val recordedSwitch = value(MigrationMetaKey.PRIMARY_SWITCHED_AT)?.toLongOrNull()
                if (recordedSwitch == null || recordedSwitch < switchedAtEpochMillis) {
                    set(MigrationMetaKey.PRIMARY_SWITCHED_AT, switchedAtEpochMillis.toString())
                    set(MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM, checksum)
                }
                for (key in unfinishedLandingKeys) set(key, null)
                if (retirement != null) {
                    setRetirement(retirement)
                    for (key in statisticKeys) set(key, null)
                }
                addIssues(issues)
                true
            }.valueOrNull() ?: false
    }

    /**
     * 記下改回以平台資料庫為主的時間，並清除沒有完成的寫回
     *
     * @param landedAtEpochMillis 改回的時間 (epoch 毫秒)；要晚於切換的時間，否則共用資料庫仍被當作主要來源
     * @return 是否已寫入
     */
    public suspend fun recordLanding(landedAtEpochMillis: Long): Boolean = state
        .edit {
            set(MigrationMetaKey.LANDED_AT, landedAtEpochMillis.toString())
            for (key in unfinishedLandingKeys) set(key, null)
        }.isSuccess
}

/**
 * 建立 [PrimarySwitchJournal]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫的連線
 * @param clock 問題紀錄與比對時間的來源
 * @return 新的 [PrimarySwitchJournal]
 */
public fun makePrimarySwitchJournal(handle: DatabaseHandle, clock: Clock): PrimarySwitchJournal =
    PrimarySwitchJournal(handle, clock)

/**
 * 切換前一次比對的結果
 *
 * @property code 寫進遷移狀態的代碼
 * @property isRebuildRequired 是否標記帳本待重建
 */
public enum class ComparisonOutcome(internal val code: String, internal val isRebuildRequired: Boolean) {

    /** 兩邊相同 */
    MATCHED("matched", isRebuildRequired = false),

    /** 資料相同，但讀取的結果不同 */
    RESULT_MISMATCHED("resultMismatched", isRebuildRequired = false),

    /** 資料不同 */
    MISMATCHED("mismatched", isRebuildRequired = true),

    /** 平台資料庫沒有訂單而共用資料庫有 */
    LEGACY_STORE_EMPTY("legacyStoreEmpty", isRebuildRequired = false),
}

/**
 * 平台資料庫退役的紀錄；時間都是 epoch 毫秒
 *
 * @property writeBackStoppedAtEpochMillis 停止寫回平台資料庫的時間
 * @property legacyStoreRetiredAtEpochMillis 退役的時間；早於改回以平台資料庫為主的時間時，這筆紀錄已經失效
 * @property legacyDataThroughEpochMillis 平台資料庫的資料截至哪個時間
 */
public data class LegacyStoreRetirement(
    val writeBackStoppedAtEpochMillis: Long,
    val legacyStoreRetiredAtEpochMillis: Long,
    val legacyDataThroughEpochMillis: Long,
)

/**
 * 在目前的交易寫入退役的三個鍵
 *
 * @param retirement 要寫入的紀錄
 */
internal fun MigrationStateEditor.setRetirement(retirement: LegacyStoreRetirement) {
    set(MigrationMetaKey.WRITE_BACK_STOPPED_AT, retirement.writeBackStoppedAtEpochMillis.toString())
    set(MigrationMetaKey.LEGACY_STORE_RETIRED_AT, retirement.legacyStoreRetiredAtEpochMillis.toString())
    set(MigrationMetaKey.LEGACY_DATA_THROUGH, retirement.legacyDataThroughEpochMillis.toString())
}

/** 之前的版本把資料寫回平台資料庫時留下的鍵；任何一個存在就代表那一次沒有完成 */
internal val unfinishedLandingKeys = listOf(
    MigrationMetaKey.LANDING_ATTEMPT_COUNT,
    MigrationMetaKey.LANDING_BACKUP_NAME,
    MigrationMetaKey.LANDING_STOP,
)

/** 影子期、公式對照與對齊的統計；退役之後不再使用 */
private val statisticKeys = listOf(
    MigrationMetaKey.SHADOW_STARTED_AT,
    MigrationMetaKey.SHADOW_WRITE_COUNT,
    MigrationMetaKey.SHADOW_CHECK_COUNT,
    MigrationMetaKey.SHADOW_MISMATCH_COUNT,
    MigrationMetaKey.SHADOW_QUEUE_LOST_COUNT,
    MigrationMetaKey.SHADOW_LAST_CHECK_AT,
    MigrationMetaKey.SHADOW_LAST_CHECK_RESULT,
    MigrationMetaKey.FORMULA_CHECK_COUNT,
    MigrationMetaKey.FORMULA_MISMATCH_COUNT,
    MigrationMetaKey.FORMULA_LAST_CHECK_AT,
    MigrationMetaKey.ALIGNMENT_COUNT,
    MigrationMetaKey.ALIGNMENT_LAST_AT,
    MigrationMetaKey.ALIGNMENT_LAST_RESULT,
    MigrationMetaKey.ALIGNMENT_BACKUP_NAME,
    MigrationMetaKey.ORDERS_MISSING_PHOTOS,
)
