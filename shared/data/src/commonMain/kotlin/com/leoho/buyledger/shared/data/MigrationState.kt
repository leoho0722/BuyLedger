package com.leoho.buyledger.shared.data

import kotlin.time.Instant

/**
 * 遷移狀態可用的鍵
 *
 * 值是字串：時間是 epoch 毫秒，計數是整數，結構化的內容是 JSON
 *
 * @property rawValue 寫進資料庫的鍵
 * @property isClearedWithLedger 是否隨帳本一起清除
 */
public enum class MigrationMetaKey(
    internal val rawValue: String,
    internal val isClearedWithLedger: Boolean,
) {

    /** 匯入完成的時間；存在時代表帳本已填入資料 */
    IMPORT_COMPLETED_AT("importCompletedAt", isClearedWithLedger = true),

    /** 匯入來源的資料集 checksum */
    IMPORT_SOURCE_CHECKSUM("importSourceChecksum", isClearedWithLedger = true),

    /** 執行匯入的 App 版本 */
    IMPORT_APP_VERSION("importAppVersion", isClearedWithLedger = true),

    /** 匯入的各類紀錄筆數 */
    IMPORT_ENTITY_COUNTS("importEntityCounts", isClearedWithLedger = true),

    /** 最近一次匯入的結果 */
    IMPORT_LAST_OUTCOME("importLastOutcome", isClearedWithLedger = false),

    /** 連續匯入失敗的次數 */
    IMPORT_CONSECUTIVE_FAILURES("importConsecutiveFailures", isClearedWithLedger = false),
}

/**
 * 遷移時發現的一個資料問題；不放姓名、備註、金額與主檔名稱
 *
 * @property createdAt 發現的時間
 * @property code 問題的代碼
 * @property entity 紀錄的種類
 * @property reference 紀錄的編號或位置
 * @property detail 代碼與欄位名
 */
public data class MigrationIssue(
    val createdAt: Instant,
    val code: String,
    val entity: String,
    val reference: String,
    val detail: String,
)
