package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationIssue
import kotlin.time.Clock

/**
 * 遷移時發現、還沒記錄的一個問題；不可以放姓名、備註、金額與主檔名稱
 *
 * @property code 問題的代碼
 * @property entity 紀錄的種類，也就是資料集裡的種類名稱；和特定種類無關時是空字串
 * @property reference 訂單、開團與提醒是編號，主檔是 `#<依名稱排序的位置>` (從 1 開始)；和特定紀錄無關時是空字串，
 *     遷移狀態遺失時是移開後的目錄名
 * @property detail 欄位名、失敗原因的代碼，或兩邊的筆數與 checksum；平台資料庫的資料不是最新時是原因的代碼
 */
public data class MigrationFinding(
    val code: String,
    val entity: String,
    val reference: String,
    val detail: String,
)

/**
 * 把清單裡的問題加上發現的時間
 *
 * @param clock 發現時間的來源
 * @return 依原本順序的問題，發現時間都相同
 */
internal fun List<MigrationFinding>.toIssues(clock: Clock): List<MigrationIssue> {
    val now = clock.now()
    return map { MigrationIssue(now, it.code, it.entity, it.reference, it.detail) }
}

/**
 * 由共用模組記錄的問題代碼；其餘代碼由平台在匯入前的掃描決定
 *
 * @property code 寫進問題紀錄的代碼
 */
public enum class SharedFindingCode(public val code: String) {

    /** 匯入之後兩邊的內容不同 */
    CHECKSUM_MISMATCH("checksumMismatch"),

    /** 寫入之後讀不出來，無法比對 */
    CHECKSUM_UNAVAILABLE("checksumUnavailable"),

    /** 寫入時違反資料表的限制 */
    CONSTRAINT_VIOLATION("constraintViolation"),

    /** 有一個欄位的值讀不懂，或超出能保存的範圍 */
    INVALID_VALUE("invalidValue"),

    /** 寫不進共用資料庫 */
    WRITE_FAILED("writeFailed"),

    /** 照片沒有放進照片目錄 */
    PHOTO_FAILED("photoFailed"),

    /** 移開的資料庫讀不出遷移狀態，先前的統計與問題沒有帶到新的資料庫 */
    MIGRATION_META_LOST("migrationMetaLost"),
}
