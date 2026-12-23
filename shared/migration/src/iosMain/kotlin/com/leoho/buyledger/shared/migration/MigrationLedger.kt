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
import kotlin.time.Clock

/** 共用資料庫的開啟與遷移狀態，供平台的遷移引擎使用 */
public class MigrationLedger internal constructor(
    private val handle: DatabaseHandle,
    private val location: LedgerStorageLocation,
    private val clock: Clock,
) {

    private val state = MigrationStateRepository(handle)
    private val dataset = LedgerDatasetRepository(handle)

    /** 開啟既有的共用資料庫；檔案不在時不會建立 */
    public suspend fun open(): OpenLedgerResult = when (handle.openExisting(location)) {
        OpenDatabaseResult.Opened, OpenDatabaseResult.AlreadyOpen -> OpenLedgerResult.OPENED
        OpenDatabaseResult.Missing -> OpenLedgerResult.MISSING
        is OpenDatabaseResult.NewerSchema -> OpenLedgerResult.NEWER_SCHEMA
        is OpenDatabaseResult.Unreadable -> OpenLedgerResult.UNREADABLE
    }

    /** 目前的遷移狀態；資料庫沒有開啟、讀取失敗或保存的內容讀不懂時為 `null` */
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
            )
        } catch (_: NumberFormatException) {
            null
        }
    }

    /** 記錄問題，已經記錄過的略過；回傳是否已寫入 */
    public suspend fun addIssues(findings: List<MigrationFinding>): Boolean =
        state.addIssues(findings.toIssues(clock)).isSuccess

    /** 連續匯入失敗的次數歸零，使用者要求重新檢查時使用；回傳是否已寫入 */
    public suspend fun resetImportFailures(): Boolean =
        state.update(mapOf(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to null)).isSuccess

    /**
     * 清理沒有訂單使用的照片檔，App 每次啟動、開啟共用資料庫之後呼叫一次
     *
     * 匯入還沒有完成時不清理並回傳 `false`：照片比訂單先放好，這時清理會刪掉下次匯入要沿用的檔案
     */
    public suspend fun cleanUpPhotos(): Boolean {
        if (state.value(MigrationMetaKey.IMPORT_COMPLETED_AT).valueOrNull() == null) return false
        return handle.cleanUpPhotos().isSuccess
    }
}

/** 建立 [MigrationLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別 */
public fun makeMigrationLedger(
    handle: DatabaseHandle,
    location: LedgerStorageLocation,
    clock: Clock,
): MigrationLedger = MigrationLedger(handle, location, clock)

/** 開啟共用資料庫的結果 */
public enum class OpenLedgerResult {

    /** 已開啟 */
    OPENED,

    /** 還沒有共用資料庫 */
    MISSING,

    /** 由較新版本的 App 寫入，沒有開啟 */
    NEWER_SCHEMA,

    /** 檔案存在但打不開 */
    UNREADABLE,
}

/**
 * 共用資料庫裡的遷移狀態；時間都是 epoch 毫秒
 *
 * @property importCompletedAtEpochMillis 匯入完成的時間；沒有完成時為 `null`
 * @property importLastOutcome 最近一次匯入的結果；沒有匯入過或讀不懂時為 `null`
 * @property importConsecutiveFailures 連續匯入失敗的次數
 * @property primarySwitchedAtEpochMillis 改以共用資料庫為主要來源的時間
 * @property landedAtEpochMillis 資料寫回平台資料庫的時間；晚於切換的時間時，共用資料庫不再是主要來源
 * @property recordCounts 帳本每一種紀錄的筆數
 * @property issues 記錄過的問題，依記錄的順序
 */
public data class MigrationLedgerStatus(
    val importCompletedAtEpochMillis: Long?,
    val importLastOutcome: ImportOutcome?,
    val importConsecutiveFailures: Int,
    val primarySwitchedAtEpochMillis: Long?,
    val landedAtEpochMillis: Long?,
    val recordCounts: LedgerRecordCounts,
    val issues: List<RecordedIssue>,
)

/** 記錄在共用資料庫的一個問題；[createdAtEpochMillis] 之外的欄位見 [MigrationFinding] */
public data class RecordedIssue(
    val createdAtEpochMillis: Long,
    val code: String,
    val entity: String,
    val reference: String,
    val detail: String,
)

internal fun <T> PersistenceResult<T>.valueOrNull(): T? = (this as? PersistenceResult.Success)?.value

internal fun PersistenceResult<*>.failureOrNull(): PersistenceFailure? = (this as? PersistenceResult.Failure)?.failure

internal val PersistenceResult<*>.isSuccess: Boolean get() = this is PersistenceResult.Success
