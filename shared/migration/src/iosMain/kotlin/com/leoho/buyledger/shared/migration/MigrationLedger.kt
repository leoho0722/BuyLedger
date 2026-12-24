package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerDatasetRepository
import com.leoho.buyledger.shared.data.LedgerRecordCounts
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.diagnosticCode
import kotlin.time.Clock

/**
 * 共用資料庫的開啟與遷移狀態，供平台的遷移引擎使用
 *
 * @property handle 共用資料庫的連線
 * @property location 共用資料庫與照片的位置
 * @property clock 問題紀錄時間的來源
 */
public class MigrationLedger internal constructor(
    private val handle: DatabaseHandle,
    private val location: LedgerStorageLocation,
    private val clock: Clock,
) {

    /** 遷移狀態與問題的讀寫 */
    private val state = MigrationStateRepository(handle)

    /** 帳本紀錄筆數的讀取 */
    private val dataset = LedgerDatasetRepository(handle)

    /**
     * 開啟既有的共用資料庫；檔案不在時不會建立
     *
     * @return 開啟的結果；原本就開著時也是 [OpenLedgerResult.Opened]
     */
    public suspend fun open(): OpenLedgerResult = when (val result = handle.openExisting(location)) {
        OpenDatabaseResult.Opened, OpenDatabaseResult.AlreadyOpen -> OpenLedgerResult.Opened
        OpenDatabaseResult.Missing -> OpenLedgerResult.Missing
        is OpenDatabaseResult.NewerSchema -> OpenLedgerResult.NewerSchema(result.version)
        // 和讀寫失敗採用同一套代碼；例外的訊息可能帶有路徑或資料的內容，不交給平台
        is OpenDatabaseResult.Unreadable ->
            OpenLedgerResult.Unreadable(PersistenceFailure.FetchFailed(result.cause).diagnosticCode)
    }

    /**
     * 讀取目前的遷移狀態
     *
     * 最近一次匯入的結果、連續失敗的次數，以及影子期、公式對照、落地與對齊的紀錄讀不懂時，只有那一項當作沒有
     *
     * @return 目前的遷移狀態；資料庫沒有開啟、讀取失敗，或匯入完成、切換、寫回的時間讀不懂時為 `null`
     */
    public suspend fun status(): MigrationLedgerStatus? {
        val values = state.values().valueOrNull() ?: return null
        val counts = dataset.countRecords().valueOrNull() ?: return null
        val issues = state.fetchIssues().valueOrNull() ?: return null
        return try {
            MigrationLedgerStatus(
                importCompletedAtEpochMillis = values[MigrationMetaKey.IMPORT_COMPLETED_AT]?.toLong(),
                importLastOutcome = ImportOutcome.entries
                    .firstOrNull { it.code == values[MigrationMetaKey.IMPORT_LAST_OUTCOME] },
                // 移開資料庫時會沿用次數，讀不懂時當成 0，新的資料庫才不會也讀不出來
                importConsecutiveFailures =
                    values[MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES]?.toIntOrNull() ?: 0,
                primarySwitchedAtEpochMillis = values[MigrationMetaKey.PRIMARY_SWITCHED_AT]?.toLong(),
                landedAtEpochMillis = values[MigrationMetaKey.LANDED_AT]?.toLong(),
                recordCounts = counts,
                issues = issues.map {
                    RecordedIssue(it.createdAt.toEpochMilliseconds(), it.code, it.entity, it.reference, it.detail)
                },
                shadow = values.shadowStatistics(),
                isRebuildPending = values.isRebuildPending(),
                formula = values.formulaCheckStatistics(),
                landing = LandingProgress(
                    attemptCount = values.counter(MigrationMetaKey.LANDING_ATTEMPT_COUNT),
                    backupName = values[MigrationMetaKey.LANDING_BACKUP_NAME],
                    stop = values[MigrationMetaKey.LANDING_STOP]?.let(::landingStop),
                ),
                lastAlignment = values.lastAlignment(),
                alignmentBackupName = values[MigrationMetaKey.ALIGNMENT_BACKUP_NAME],
                orderIdsMissingPhotos = values[MigrationMetaKey.ORDERS_MISSING_PHOTOS]?.let(::jsonStrings).orEmpty(),
            )
        } catch (_: NumberFormatException) {
            null
        }
    }

    /**
     * 記錄問題，已經記錄過的略過
     *
     * @param findings 要記錄的問題
     * @return 是否已寫入
     */
    public suspend fun addIssues(findings: List<MigrationFinding>): Boolean =
        state.addIssues(findings.toIssues(clock)).isSuccess

    /**
     * 連續匯入失敗的次數歸零，使用者要求重新檢查時使用
     *
     * @return 是否已寫入
     */
    public suspend fun resetImportFailures(): Boolean =
        state.update(mapOf(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to null)).isSuccess

    /**
     * 清理沒有訂單使用的照片檔，App 每次啟動、開啟共用資料庫之後呼叫一次
     *
     * 匯入還沒有完成時不清理：照片比訂單先放好，這時清理會刪掉下次匯入要沿用的檔案
     *
     * @return 是否執行了清理；匯入還沒有完成、讀不出狀態或清理失敗時為 `false`
     */
    public suspend fun cleanUpPhotos(): Boolean {
        if (state.value(MigrationMetaKey.IMPORT_COMPLETED_AT).valueOrNull() == null) return false
        return handle.cleanUpPhotos().isSuccess
    }
}

/**
 * 建立 [MigrationLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫的連線
 * @param location 共用資料庫與照片的位置
 * @param clock 問題紀錄時間的來源
 * @return 新的 [MigrationLedger]
 */
public fun makeMigrationLedger(
    handle: DatabaseHandle,
    location: LedgerStorageLocation,
    clock: Clock,
): MigrationLedger = MigrationLedger(handle, location, clock)

/** 開啟共用資料庫的結果 */
public sealed interface OpenLedgerResult {

    /** 已開啟 */
    public data object Opened : OpenLedgerResult

    /** 還沒有共用資料庫 */
    public data object Missing : OpenLedgerResult

    /**
     * 由較新版本的 App 寫入，沒有開啟
     *
     * @property version 檔案的 schema 版本
     */
    public data class NewerSchema(val version: Long) : OpenLedgerResult

    /**
     * 檔案存在但打不開
     *
     * @property diagnosticCode 供診斷的代碼，不含例外的訊息
     */
    public data class Unreadable(val diagnosticCode: String) : OpenLedgerResult
}

/**
 * 共用資料庫裡的遷移狀態；時間都是 epoch 毫秒
 *
 * @property importCompletedAtEpochMillis 匯入完成的時間；沒有完成時為 `null`
 * @property importLastOutcome 最近一次完成或算作失敗的匯入結果；沒有這樣的結果或讀不懂時為 `null`
 * @property importConsecutiveFailures 連續匯入失敗的次數
 * @property primarySwitchedAtEpochMillis 改以共用資料庫為主要來源的時間；沒有紀錄時為 `null`
 * @property landedAtEpochMillis 資料寫回平台資料庫的時間，沒有紀錄時為 `null`；晚於切換的時間時，
 *     共用資料庫不再是主要來源
 * @property recordCounts 帳本每一種紀錄的筆數
 * @property issues 記錄過的問題，依記錄的順序
 * @property shadow 影子期的統計
 * @property isRebuildPending 帳本和平台資料庫不一致，要清空後重新匯入
 * @property formula 公式對照的統計
 * @property landing 進行中的落地；沒有時次數為 0
 * @property lastAlignment 最近一次完成的對齊；沒有或讀不懂時為 `null`
 * @property alignmentBackupName 切換後還沒完成的對齊使用的冷備份目錄名；沒有時為 `null`
 * @property orderIdsMissingPhotos 兩邊都沒有照片檔的訂單編號；沒有或讀不懂時是空清單
 */
public data class MigrationLedgerStatus(
    val importCompletedAtEpochMillis: Long?,
    val importLastOutcome: ImportOutcome?,
    val importConsecutiveFailures: Int,
    val primarySwitchedAtEpochMillis: Long?,
    val landedAtEpochMillis: Long?,
    val recordCounts: LedgerRecordCounts,
    val issues: List<RecordedIssue>,
    val shadow: ShadowStatistics,
    val isRebuildPending: Boolean,
    val formula: FormulaCheckStatistics,
    val landing: LandingProgress,
    val lastAlignment: AlignmentSummary?,
    val alignmentBackupName: String?,
    val orderIdsMissingPhotos: List<String>,
)

/**
 * 影子期的統計；沒有值或讀不懂時，次數是 0，時間與比對結果是 `null`
 *
 * @property startedAtEpochMillis 第一次開始重做寫入的時間
 * @property writeCount 重做寫入的次數
 * @property checkCount 比對的次數
 * @property mismatchCount 比對結果不符的次數
 * @property queueLostCount 有寫入沒有重做到的次數
 * @property lastCheckAtEpochMillis 最近一次比對的時間
 * @property lastCheckOutcome 最近一次比對的結果
 */
public data class ShadowStatistics(
    val startedAtEpochMillis: Long?,
    val writeCount: Int,
    val checkCount: Int,
    val mismatchCount: Int,
    val queueLostCount: Int,
    val lastCheckAtEpochMillis: Long?,
    val lastCheckOutcome: ComparisonOutcome?,
)

/**
 * 公式對照的統計；沒有值或讀不懂時，次數是 0，時間是 `null`
 *
 * @property checkCount 對照的次數
 * @property mismatchCount 有任何不同的次數
 * @property lastCheckAtEpochMillis 最近一次對照的時間
 */
public data class FormulaCheckStatistics(
    val checkCount: Int,
    val mismatchCount: Int,
    val lastCheckAtEpochMillis: Long?,
)

/**
 * 進行中的落地
 *
 * @property attemptCount 已經試過的次數
 * @property backupName 冷備份的目錄名；沒有紀錄時為 `null`
 * @property stop 上一次停下的原因；執行到一半就終止、沒有試過或讀不懂時為 `null`
 */
public data class LandingProgress(
    val attemptCount: Int,
    val backupName: String?,
    val stop: LandingStop?,
)

/**
 * 最近一次完成的對齊
 *
 * @property count 完成對齊的次數
 * @property completedAtEpochMillis 完成的時間
 * @property insertedCount 新增的筆數
 * @property updatedCount 改寫的筆數
 * @property removedCount 刪除的筆數
 * @property backupName 對齊之前的冷備份目錄名
 */
public data class AlignmentSummary(
    val count: Int,
    val completedAtEpochMillis: Long,
    val insertedCount: Int,
    val updatedCount: Int,
    val removedCount: Int,
    val backupName: String,
)

/**
 * 記錄在共用資料庫的一個問題；內容欄位的填寫規則見 [MigrationFinding]
 *
 * @property createdAtEpochMillis 發現的時間，epoch 毫秒
 * @property code 問題的代碼
 * @property entity 紀錄的種類名稱
 * @property reference 紀錄的編號或位置
 * @property detail 欄位名、原因代碼等診斷內容
 */
public data class RecordedIssue(
    val createdAtEpochMillis: Long,
    val code: String,
    val entity: String,
    val reference: String,
    val detail: String,
)

/**
 * 讀出 [key] 保存的次數
 *
 * @param key 保存次數的鍵
 * @return 保存的次數；沒有值或讀不懂時為 0
 */
private fun Map<MigrationMetaKey, String>.counter(key: MigrationMetaKey): Int = this[key]?.toIntOrNull() ?: 0

/**
 * 讀出 [key] 保存的時間
 *
 * @param key 保存時間的鍵
 * @return epoch 毫秒；沒有值或讀不懂時為 `null`
 */
private fun Map<MigrationMetaKey, String>.epochMillis(key: MigrationMetaKey): Long? = this[key]?.toLongOrNull()

/**
 * 從遷移狀態取出影子期的統計
 *
 * @return 影子期的統計；沒有值或讀不懂時，次數是 0，時間與比對結果是 `null`
 */
private fun Map<MigrationMetaKey, String>.shadowStatistics() = ShadowStatistics(
    startedAtEpochMillis = epochMillis(MigrationMetaKey.SHADOW_STARTED_AT),
    writeCount = counter(MigrationMetaKey.SHADOW_WRITE_COUNT),
    checkCount = counter(MigrationMetaKey.SHADOW_CHECK_COUNT),
    mismatchCount = counter(MigrationMetaKey.SHADOW_MISMATCH_COUNT),
    queueLostCount = counter(MigrationMetaKey.SHADOW_QUEUE_LOST_COUNT),
    lastCheckAtEpochMillis = epochMillis(MigrationMetaKey.SHADOW_LAST_CHECK_AT),
    lastCheckOutcome = ComparisonOutcome.entries
        .firstOrNull { it.code == this[MigrationMetaKey.SHADOW_LAST_CHECK_RESULT] },
)

/**
 * 判斷帳本是否標記為待重建
 *
 * 標記記的是當時的匯入完成時間；不認得標記的舊版重新匯入後兩者不同，帳本已經換過
 *
 * @return 有標記而且記的匯入完成時間和目前相同時為 `true`
 */
private fun Map<MigrationMetaKey, String>.isRebuildPending(): Boolean {
    val markedImport = this[MigrationMetaKey.SHADOW_REBUILD_PENDING] ?: return false
    return markedImport == this[MigrationMetaKey.IMPORT_COMPLETED_AT].orEmpty()
}

/**
 * 從遷移狀態取出公式對照的統計
 *
 * @return 公式對照的統計；沒有值或讀不懂時，次數是 0，時間是 `null`
 */
private fun Map<MigrationMetaKey, String>.formulaCheckStatistics() = FormulaCheckStatistics(
    checkCount = counter(MigrationMetaKey.FORMULA_CHECK_COUNT),
    mismatchCount = counter(MigrationMetaKey.FORMULA_MISMATCH_COUNT),
    lastCheckAtEpochMillis = epochMillis(MigrationMetaKey.FORMULA_LAST_CHECK_AT),
)

/**
 * 從遷移狀態取出最近一次完成的對齊
 *
 * @return 對齊的紀錄；沒有完成時間或結果，或其中一項讀不懂時為 `null`
 */
private fun Map<MigrationMetaKey, String>.lastAlignment(): AlignmentSummary? {
    val completedAt = epochMillis(MigrationMetaKey.ALIGNMENT_LAST_AT) ?: return null
    val result = this[MigrationMetaKey.ALIGNMENT_LAST_RESULT] ?: return null
    return alignmentSummary(result, counter(MigrationMetaKey.ALIGNMENT_COUNT), completedAt)
}

/**
 * 取出成功結果的內容
 *
 * @param T 內容的型別
 * @return 成功時是內容 (內容本身可以是 `null`)，失敗時為 `null`
 */
internal fun <T> PersistenceResult<T>.valueOrNull(): T? = (this as? PersistenceResult.Success)?.value

/**
 * 取出失敗的原因
 *
 * @return 失敗的原因；成功時為 `null`
 */
internal fun PersistenceResult<*>.failureOrNull(): PersistenceFailure? = (this as? PersistenceResult.Failure)?.failure

/** 結果是否成功 */
internal val PersistenceResult<*>.isSuccess: Boolean get() = this is PersistenceResult.Success
