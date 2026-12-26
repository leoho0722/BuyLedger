package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import kotlin.time.Clock

/**
 * 以共用資料庫為主要來源之後的紀錄；資料庫沒有開啟時每個操作都回傳 `false` 或 `null`
 *
 * @param handle 共用資料庫
 * @property clock 記錄時間使用的時鐘
 */
public class SharedPrimaryJournal internal constructor(
    handle: DatabaseHandle,
    private val clock: Clock,
) {

    /** 共用資料庫裡的遷移狀態 */
    private val state = MigrationStateRepository(handle)

    /**
     * 記下切換並清除沒有完成的落地，同一個交易；中斷後可以重做
     *
     * 記錄的時間相同或較新時只清除落地，保留原本的 checksum 與進行中的對齊
     *
     * @param switchedAtEpochMillis 狀態檔記錄的切換時間
     * @param checksum 切換當時的資料集 checksum；補寫時不知道，為 `null`
     * @return 是否已寫入；匯入沒有完成時不寫入，為 `false`
     */
    public suspend fun recordSwitch(switchedAtEpochMillis: Long, checksum: String?): Boolean =
        state.edit {
            if (value(MigrationMetaKey.IMPORT_COMPLETED_AT) == null) return@edit false
            val recordedSwitch = value(MigrationMetaKey.PRIMARY_SWITCHED_AT)?.toLongOrNull()
            if (recordedSwitch == null || recordedSwitch < switchedAtEpochMillis) {
                set(MigrationMetaKey.PRIMARY_SWITCHED_AT, switchedAtEpochMillis.toString())
                set(MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM, checksum)
                // 上一次切換留下的備份不是這次對齊之前的內容，不可以沿用
                set(MigrationMetaKey.ALIGNMENT_BACKUP_NAME, null)
                set(MigrationMetaKey.ORDERS_MISSING_PHOTOS, null)
            }
            set(MigrationMetaKey.LANDING_ATTEMPT_COUNT, null)
            set(MigrationMetaKey.LANDING_BACKUP_NAME, null)
            set(MigrationMetaKey.LANDING_STOP, null)
            true
        }.valueOrNull() ?: false

    /**
     * 切換後一次比對的結果與差異，同一個交易；和影子期不同，不標記待重建
     *
     * @param outcome 比對的結果
     * @param findings 差異；相同時是空清單
     * @param plannedBackupName 接著要對齊時使用的冷備份目錄名；已經有進行中的對齊時沿用原本的名稱。
     * 不需要對齊時為 `null`
     * @return 記錄之後的狀態；沒有寫入時為 `null`
     */
    public suspend fun recordComparison(
        outcome: ComparisonOutcome,
        findings: List<MigrationFinding>,
        plannedBackupName: String?,
    ): PrimaryComparisonRecord? {
        val issues = findings.toIssues(clock)
        return state.edit {
            increment(MigrationMetaKey.SHADOW_CHECK_COUNT)
            outcome.extraCounter?.let { increment(it) }
            set(MigrationMetaKey.SHADOW_LAST_CHECK_AT, clock.now().toEpochMilliseconds().toString())
            set(MigrationMetaKey.SHADOW_LAST_CHECK_RESULT, outcome.code)
            plannedBackupName?.let { setIfAbsent(MigrationMetaKey.ALIGNMENT_BACKUP_NAME, it) }
            addIssues(issues)
            PrimaryComparisonRecord(value(MigrationMetaKey.ALIGNMENT_BACKUP_NAME))
        }.valueOrNull()
    }

    /**
     * 兩邊已經相同：清除進行中的對齊，並取代照片找不到的訂單清單，同一個交易
     *
     * @param orderIdsMissingPhotos 兩邊都沒有照片檔的訂單編號；沒有時是空清單
     * @return 是否已寫入
     */
    public suspend fun finishAlignment(orderIdsMissingPhotos: List<String>): Boolean =
        state.update(
            mapOf(
                MigrationMetaKey.ALIGNMENT_BACKUP_NAME to null,
                MigrationMetaKey.ORDERS_MISSING_PHOTOS to
                    orderIdsMissingPhotos.takeIf { it.isNotEmpty() }?.toJsonArray(),
            ),
        ).isSuccess
}

/**
 * 建立 [SharedPrimaryJournal]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫
 * @param clock 記錄時間使用的時鐘
 * @return 使用 [handle] 的紀錄
 */
public fun makeSharedPrimaryJournal(handle: DatabaseHandle, clock: Clock): SharedPrimaryJournal =
    SharedPrimaryJournal(handle, clock)

/**
 * 記錄一次切換後的比對之後的狀態
 *
 * @property backupName 進行中的對齊使用的冷備份目錄名；沒有進行中的對齊時為 `null`
 */
public data class PrimaryComparisonRecord(val backupName: String?)
