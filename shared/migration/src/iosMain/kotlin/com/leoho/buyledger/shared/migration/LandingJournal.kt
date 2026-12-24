package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import kotlin.time.Clock

/** 把資料寫回平台資料庫 (落地與對齊) 的紀錄；資料庫沒有開啟時每個操作都回傳 `false` 或 `null` */
public class LandingJournal internal constructor(
    handle: DatabaseHandle,
    private val clock: Clock,
) {

    private val state = MigrationStateRepository(handle)

    /**
     * 開始一次落地：次數加一；還沒有備份名稱時記下 [plannedBackupName]；
     * 記錄的切換時間不在或比 [switchedAtEpochMillis] 舊時補寫。同一個交易，失敗時為 `null`
     */
    public suspend fun recordAttempt(plannedBackupName: String, switchedAtEpochMillis: Long): LandingAttempt? =
        state.edit {
            val attemptCount = increment(MigrationMetaKey.LANDING_ATTEMPT_COUNT)
            // 重試沿用第一次的名稱，最早的備份才是落地之前的內容
            setIfAbsent(MigrationMetaKey.LANDING_BACKUP_NAME, plannedBackupName)
            val backupName = value(MigrationMetaKey.LANDING_BACKUP_NAME) ?: plannedBackupName
            val recordedSwitch = value(MigrationMetaKey.PRIMARY_SWITCHED_AT)?.toLongOrNull()
            if (recordedSwitch == null || recordedSwitch < switchedAtEpochMillis) {
                set(MigrationMetaKey.PRIMARY_SWITCHED_AT, switchedAtEpochMillis.toString())
            }
            LandingAttempt(attemptCount, backupName)
        }.valueOrNull()

    /** 刪除之前先記下每一筆。回傳是否已寫入 */
    public suspend fun recordRemovals(findings: List<MigrationFinding>): Boolean =
        state.addIssues(findings.toIssues(clock)).isSuccess

    /** 對齊完成的筆數與備份名稱；完成次數加一。回傳是否已寫入 */
    public suspend fun recordAlignment(
        insertedCount: Int,
        updatedCount: Int,
        removedCount: Int,
        backupName: String,
    ): Boolean {
        val completedAt = clock.now().toEpochMilliseconds().toString()
        val result = alignmentResultJson(insertedCount, updatedCount, removedCount, backupName)
        return state.edit {
            increment(MigrationMetaKey.ALIGNMENT_COUNT)
            set(MigrationMetaKey.ALIGNMENT_LAST_AT, completedAt)
            set(MigrationMetaKey.ALIGNMENT_LAST_RESULT, result)
        }.isSuccess
    }

    /** 落地完成：記下時間，清掉次數與備份名稱。回傳是否已寫入 */
    public suspend fun finish(landedAtEpochMillis: Long): Boolean =
        state.update(
            mapOf(
                MigrationMetaKey.LANDED_AT to landedAtEpochMillis.toString(),
                MigrationMetaKey.LANDING_ATTEMPT_COUNT to null,
                MigrationMetaKey.LANDING_BACKUP_NAME to null,
            ),
        ).isSuccess
}

/** 建立 [LandingJournal]；不寫成公開的建構式，Swift 才不會看到資料庫的型別 */
public fun makeLandingJournal(handle: DatabaseHandle, clock: Clock): LandingJournal = LandingJournal(handle, clock)

/**
 * 一次落地的開始
 *
 * @property attemptCount 包含這一次在內試過的次數
 * @property backupName 冷備份要使用的目錄名
 */
public data class LandingAttempt(
    val attemptCount: Int,
    val backupName: String,
)

/** `alignmentLastResult` 的 JSON；鍵是固定的英文名稱，只有備份名稱需要跳脫 */
private fun alignmentResultJson(
    insertedCount: Int,
    updatedCount: Int,
    removedCount: Int,
    backupName: String,
): String {
    val escapedName = backupName.replace("\\", "\\\\").replace("\"", "\\\"")
    return "{\"inserted\":$insertedCount,\"updated\":$updatedCount,\"removed\":$removedCount," +
        "\"backupName\":\"$escapedName\"}"
}

private val alignmentResultPattern =
    Regex("""\{"inserted":(\d+),"updated":(\d+),"removed":(\d+),"backupName":"((?:[^"\\]|\\["\\])*)"\}""")

private val escapedCharacterPattern = Regex("""\\(["\\])""")

/** 讀回 [alignmentResultJson] 寫下的內容；讀不懂時為 `null` */
internal fun alignmentSummary(json: String, count: Int, completedAtEpochMillis: Long): AlignmentSummary? {
    val (inserted, updated, removed, backupName) =
        alignmentResultPattern.matchEntire(json)?.destructured ?: return null
    return AlignmentSummary(
        count = count,
        completedAtEpochMillis = completedAtEpochMillis,
        insertedCount = inserted.toIntOrNull() ?: return null,
        updatedCount = updated.toIntOrNull() ?: return null,
        removedCount = removed.toIntOrNull() ?: return null,
        backupName = backupName.replace(escapedCharacterPattern, "$1"),
    )
}
