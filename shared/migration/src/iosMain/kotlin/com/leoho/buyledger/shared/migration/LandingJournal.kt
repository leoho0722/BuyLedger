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
     * 開始一次落地：次數加一，移除上一次停下的原因；還沒有備份名稱時記下 [plannedBackupName]；
     * 記錄的切換時間不在或比 [switchedAtEpochMillis] 舊時補寫。同一個交易，失敗時為 `null`
     */
    public suspend fun recordAttempt(plannedBackupName: String, switchedAtEpochMillis: Long): LandingAttempt? =
        state.edit {
            val attemptCount = increment(MigrationMetaKey.LANDING_ATTEMPT_COUNT)
            set(MigrationMetaKey.LANDING_STOP, null)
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

    /** 落地沒有完成而停下時記下原因，下次啟動不再執行時才說得出來。回傳是否已寫入 */
    public suspend fun recordStop(stop: LandingStop): Boolean =
        state.update(mapOf(MigrationMetaKey.LANDING_STOP to stop.toJson())).isSuccess

    /**
     * 對齊完成的筆數與備份名稱；完成次數加一。回傳是否已寫入
     *
     * 同一份備份已經記過時是同一次落地中斷後重跑：次數不變，新增與更新累加；
     * [removedCount] 已經包含中斷之前刪除的，取較大的
     */
    public suspend fun recordAlignment(
        insertedCount: Int,
        updatedCount: Int,
        removedCount: Int,
        backupName: String,
    ): Boolean {
        val completedAt = clock.now().toEpochMilliseconds()
        return state.edit {
            val interrupted = value(MigrationMetaKey.ALIGNMENT_LAST_RESULT)
                ?.let { alignmentSummary(it, count = 0, completedAt) }
                ?.takeIf { it.backupName == backupName }
            if (interrupted == null) increment(MigrationMetaKey.ALIGNMENT_COUNT)
            set(MigrationMetaKey.ALIGNMENT_LAST_AT, completedAt.toString())
            set(
                MigrationMetaKey.ALIGNMENT_LAST_RESULT,
                alignmentResultJson(
                    insertedCount = insertedCount + (interrupted?.insertedCount ?: 0),
                    updatedCount = updatedCount + (interrupted?.updatedCount ?: 0),
                    removedCount = maxOf(removedCount, interrupted?.removedCount ?: 0),
                    backupName = backupName,
                ),
            )
        }.isSuccess
    }

    /** 落地完成：記下時間，清掉次數、備份名稱與停下的原因。回傳是否已寫入 */
    public suspend fun finish(landedAtEpochMillis: Long): Boolean =
        state.update(
            mapOf(
                MigrationMetaKey.LANDED_AT to landedAtEpochMillis.toString(),
                MigrationMetaKey.LANDING_ATTEMPT_COUNT to null,
                MigrationMetaKey.LANDING_BACKUP_NAME to null,
                MigrationMetaKey.LANDING_STOP to null,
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

/**
 * 落地停下的原因
 *
 * @property code 平台定義的代碼
 * @property orderIds 和原因有關的訂單編號；沒有時是空清單
 */
public data class LandingStop(
    val code: String,
    val orderIds: List<String>,
)

/** `landingStop` 的 JSON */
private fun LandingStop.toJson(): String =
    "{\"code\":${code.quoted()},\"orderIds\":${orderIds.toJsonArray()}}"

/** 讀回 [toJson] 寫下的內容；讀不懂時為 `null` */
internal fun landingStop(json: String): LandingStop? {
    // 訂單可能很多，不用一個樣式比對整份內容；字串依序是兩個鍵、代碼與訂單編號
    val strings = quotedStringPattern.findAll(json).map { it.groupValues[1].unescaped() }.toList()
    val code = strings.getOrNull(1) ?: return null
    return LandingStop(code, orderIds = strings.drop(3)).takeIf { it.toJson() == json }
}

/**
 * 字串的 JSON 陣列
 *
 * @return 沒有空白的陣列，順序不變
 */
internal fun List<String>.toJsonArray(): String = joinToString(",", prefix = "[", postfix = "]") { it.quoted() }

/**
 * 讀回 [toJsonArray] 寫下的內容
 *
 * @param json 陣列的內容
 * @return 字串的清單；讀不懂時為 `null`
 */
internal fun jsonStrings(json: String): List<String>? =
    quotedStringPattern.findAll(json).map { it.groupValues[1].unescaped() }.toList().takeIf { it.toJsonArray() == json }

/** `alignmentLastResult` 的 JSON；鍵是固定的英文名稱，只有備份名稱需要跳脫 */
private fun alignmentResultJson(
    insertedCount: Int,
    updatedCount: Int,
    removedCount: Int,
    backupName: String,
): String =
    "{\"inserted\":$insertedCount,\"updated\":$updatedCount,\"removed\":$removedCount," +
        "\"backupName\":${backupName.quoted()}}"

/** 字串的內容，引號與反斜線以反斜線跳脫；[quoted] 只會寫出這種形式 */
private const val ESCAPED_CONTENT = """(?:[^"\\]|\\["\\])*"""

private val quotedStringPattern = Regex(""""($ESCAPED_CONTENT)"""")

private val alignmentResultPattern =
    Regex("""\{"inserted":(\d+),"updated":(\d+),"removed":(\d+),"backupName":"($ESCAPED_CONTENT)"\}""")

private val escapedCharacterPattern = Regex("""\\(["\\])""")

private fun String.quoted(): String = "\"" + replace("\\", "\\\\").replace("\"", "\\\"") + "\""

private fun String.unescaped(): String = replace(escapedCharacterPattern, "$1")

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
        backupName = backupName.unescaped(),
    )
}
