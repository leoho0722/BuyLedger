package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerDatasetRepository
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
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

        // 檔案不在和內容不見，平台的處理相同：匯入可以重建，切換之後才當成遺失
        OpenDatabaseResult.Missing, OpenDatabaseResult.ContentLost -> OpenLedgerResult.Missing

        is OpenDatabaseResult.NewerSchema -> OpenLedgerResult.NewerSchema(result.version)

        // 和讀寫失敗採用同一套代碼；例外的訊息可能帶有路徑或資料的內容，不交給平台
        is OpenDatabaseResult.Unreadable -> OpenLedgerResult.Unreadable(
            result.cause?.let { PersistenceFailure.FetchFailed(it).diagnosticCode } ?: result.reason.name,
        )
    }

    /**
     * 開啟共用資料庫，還沒有時建立空的；新安裝與以空白帳本開始時使用
     *
     * @return 之後是否可以讀寫；檔案打不開、由較新的版本寫入或建立失敗時為 `false`
     */
    @OptIn(LedgerLifecycleApi::class)
    public suspend fun openOrCreate(): Boolean = handle.openOrCreate(location)

    /**
     * 讀取目前的遷移狀態
     *
     * 最近一次匯入的結果、匯入時的筆數、連續失敗的次數、退役與比對的時間讀不懂時，只有那一項當作沒有
     *
     * @return 目前的遷移狀態；資料庫沒有開啟、讀取失敗，或完成標記、切換、改回的時間讀不懂時為 `null`
     */
    public suspend fun status(): MigrationLedgerStatus? {
        val values = state.values().valueOrNull() ?: return null
        val counts = dataset.countRecords().valueOrNull() ?: return null
        val issues = state.fetchIssues().valueOrNull() ?: return null
        return try {
            MigrationLedgerStatus(
                importCompletedAtEpochMillis = values[MigrationMetaKey.IMPORT_COMPLETED_AT]?.toLong(),
                legacyStoreAbsentAtEpochMillis = values[MigrationMetaKey.LEGACY_STORE_ABSENT]?.toLong(),
                startedEmptyAtEpochMillis = values[MigrationMetaKey.STARTED_EMPTY_AT]?.toLong(),
                importLastOutcome = ImportOutcome.entries
                    .firstOrNull { it.code == values[MigrationMetaKey.IMPORT_LAST_OUTCOME] },
                // 移開資料庫時會沿用次數，讀不懂時當成 0，新的資料庫才不會也讀不出來
                importConsecutiveFailures =
                values[MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES]?.toIntOrNull() ?: 0,
                primarySwitchedAtEpochMillis = values[MigrationMetaKey.PRIMARY_SWITCHED_AT]?.toLong(),
                landedAtEpochMillis = values[MigrationMetaKey.LANDED_AT]?.toLong(),
                retirement = values.retirement(),
                lastMatchedAtEpochMillis = values.lastMatchedAt(),
                recordCounts = counts,
                importedRecordCounts = values[MigrationMetaKey.IMPORT_ENTITY_COUNTS]?.let(::parseEntityCounts),
                issues = issues.map {
                    RecordedIssue(it.createdAt.toEpochMilliseconds(), it.code, it.entity, it.reference, it.detail)
                },
                isRebuildPending = values.isRebuildPending(),
                unfinishedLanding = values.unfinishedLanding(),
            )
        } catch (_: NumberFormatException) {
            null
        }
    }

    /**
     * 記下這台裝置沒有平台資料庫，帳本從空白開始；已經記過時保留原本的時間
     *
     * @return 是否已寫入
     */
    public suspend fun markLegacyStoreAbsent(): Boolean = markFilled(MigrationMetaKey.LEGACY_STORE_ABSENT)

    /**
     * 記下使用者選擇以空白帳本開始；已經記過時保留原本的時間
     *
     * @return 是否已寫入
     */
    public suspend fun markStartedEmpty(): Boolean = markFilled(MigrationMetaKey.STARTED_EMPTY_AT)

    /**
     * 記錄問題，已經記錄過的略過
     *
     * @param findings 要記錄的問題
     * @return 是否已寫入
     */
    public suspend fun addIssues(findings: List<MigrationFinding>): Boolean =
        state.addIssues(findings.toIssues(clock)).isSuccess

    /**
     * 清理沒有訂單使用的照片檔，App 每次啟動、開啟共用資料庫之後呼叫一次
     *
     * 帳本還沒有填入資料時不清理：匯入時照片比訂單先放好，這時清理會刪掉下次匯入要沿用的檔案
     *
     * @return 是否執行了清理；帳本還沒有填入資料、讀不出狀態或清理失敗時為 `false`
     */
    public suspend fun cleanUpPhotos(): Boolean {
        val values = state.values().valueOrNull() ?: return false
        if (completionMarkerKeys.none(values::containsKey)) return false
        return handle.cleanUpPhotos().isSuccess
    }

    /**
     * 記下帳本已填入資料的時間；已經有值時不改動
     *
     * @param marker 完成標記的鍵
     * @return 是否已寫入
     */
    private suspend fun markFilled(marker: MigrationMetaKey): Boolean = state
        .edit {
            if (value(marker) == null) set(marker, clock.now().toEpochMilliseconds().toString())
        }.isSuccess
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

/** 代表帳本已填入資料的鍵，有其中一個就算完成；都沒有的資料庫不能當成使用者的帳本 */
internal val completionMarkerKeys = listOf(
    MigrationMetaKey.IMPORT_COMPLETED_AT,
    MigrationMetaKey.LEGACY_STORE_ABSENT,
    MigrationMetaKey.STARTED_EMPTY_AT,
)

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
 * @property legacyStoreAbsentAtEpochMillis 新安裝確認沒有平台資料庫的時間；沒有記過時為 `null`
 * @property startedEmptyAtEpochMillis 使用者選擇以空白帳本開始的時間；沒有選過時為 `null`
 * @property importLastOutcome 最近一次完成或算作失敗的匯入結果；沒有這樣的結果或讀不懂時為 `null`
 * @property importConsecutiveFailures 連續匯入失敗的次數
 * @property primarySwitchedAtEpochMillis 改以共用資料庫為主要來源的時間；沒有紀錄時為 `null`
 * @property landedAtEpochMillis 改回以平台資料庫為主的時間，沒有紀錄時為 `null`；晚於切換的時間時，
 *     共用資料庫不再是主要來源
 * @property retirement 平台資料庫退役的紀錄；沒有，或有任何一個時間讀不懂時為 `null`
 * @property lastMatchedAtEpochMillis 最近一次確定兩邊相同的時間；從來沒有相同過時為 `null`
 * @property recordCounts 帳本目前每一種紀錄的筆數
 * @property importedRecordCounts 匯入完成時每一種紀錄的筆數，當時兩邊相同；沒有匯入完成過或讀不懂時為 `null`
 * @property issues 記錄過的問題，依記錄的順序
 * @property isRebuildPending 帳本和平台資料庫不一致，要清空後重新匯入
 * @property unfinishedLanding 之前的版本沒有完成的寫回；沒有時為 `null`
 */
public data class MigrationLedgerStatus(
    val importCompletedAtEpochMillis: Long?,
    val legacyStoreAbsentAtEpochMillis: Long?,
    val startedEmptyAtEpochMillis: Long?,
    val importLastOutcome: ImportOutcome?,
    val importConsecutiveFailures: Int,
    val primarySwitchedAtEpochMillis: Long?,
    val landedAtEpochMillis: Long?,
    val retirement: LegacyStoreRetirement?,
    val lastMatchedAtEpochMillis: Long?,
    val recordCounts: LedgerRecordCounts,
    val importedRecordCounts: LedgerRecordCounts?,
    val issues: List<RecordedIssue>,
    val isRebuildPending: Boolean,
    val unfinishedLanding: UnfinishedLanding?,
)

/**
 * 之前的版本把資料寫回平台資料庫，還沒完成就停下；平台資料庫可能已經改寫了一部分
 *
 * @property backupName 寫回之前的冷備份目錄名；沒有紀錄時為 `null`
 */
public data class UnfinishedLanding(val backupName: String?)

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
 * 讀出 [key] 保存的時間
 *
 * @param key 保存時間的鍵
 * @return epoch 毫秒；沒有值或讀不懂時為 `null`
 */
private fun Map<MigrationMetaKey, String>.epochMillis(key: MigrationMetaKey): Long? = this[key]?.toLongOrNull()

/**
 * 從遷移狀態取出平台資料庫退役的紀錄
 *
 * @return 退役的紀錄；三個時間有任何一個沒有或讀不懂時為 `null`，由平台依狀態檔整組補寫
 */
private fun Map<MigrationMetaKey, String>.retirement(): LegacyStoreRetirement? = LegacyStoreRetirement(
    writeBackStoppedAtEpochMillis = epochMillis(MigrationMetaKey.WRITE_BACK_STOPPED_AT) ?: return null,
    legacyStoreRetiredAtEpochMillis = epochMillis(MigrationMetaKey.LEGACY_STORE_RETIRED_AT) ?: return null,
    legacyDataThroughEpochMillis = epochMillis(MigrationMetaKey.LEGACY_DATA_THROUGH) ?: return null,
)

/**
 * 最近一次確定兩個資料庫內容相同的時間
 *
 * 匯入、對齊與切換都在確認兩邊相同之後才記下時間。沒有 checksum 的切換是補寫或由使用者選擇，沒有比對過，不採用
 *
 * @return 各項時間中最晚的一個 (epoch 毫秒)；都沒有時為 `null`
 */
private fun Map<MigrationMetaKey, String>.lastMatchedAt(): Long? {
    val hasMatched = this[MigrationMetaKey.SHADOW_LAST_CHECK_RESULT] == ComparisonOutcome.MATCHED.code
    val isSwitchCompared = MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM in this
    return listOfNotNull(
        epochMillis(MigrationMetaKey.IMPORT_COMPLETED_AT),
        epochMillis(MigrationMetaKey.ALIGNMENT_LAST_AT),
        epochMillis(MigrationMetaKey.SHADOW_LAST_CHECK_AT).takeIf { hasMatched },
        epochMillis(MigrationMetaKey.PRIMARY_SWITCHED_AT).takeIf { isSwitchCompared },
    ).maxOrNull()
}

/**
 * 從遷移狀態取出之前的版本沒有完成的寫回
 *
 * @return 沒有完成的寫回；次數、備份名稱與停下的原因都不存在時為 `null`
 */
private fun Map<MigrationMetaKey, String>.unfinishedLanding(): UnfinishedLanding? {
    if (unfinishedLandingKeys.none(::containsKey)) return null
    return UnfinishedLanding(this[MigrationMetaKey.LANDING_BACKUP_NAME])
}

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
