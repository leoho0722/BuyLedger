package com.leoho.buyledger.shared.data

import kotlin.time.Instant
import com.leoho.buyledger.shared.data.schema.MigrationIssue as MigrationIssueRow

/**
 * 遷移狀態可用的鍵
 *
 * 值是字串：時間是 epoch 毫秒，計數是整數，結構化的內容是 JSON
 *
 * @property rawValue 寫進資料庫的鍵
 * @property isClearedWithLedger 是否隨帳本一起清除
 * @property isKeptWhenMovedAside 移開資料庫後，新的資料庫是否沿用；描述舊資料庫內容或主要來源的鍵不沿用
 */
public enum class MigrationMetaKey(
    internal val rawValue: String,
    internal val isClearedWithLedger: Boolean,
    internal val isKeptWhenMovedAside: Boolean,
) {

    /** 匯入完成的時間；存在時代表帳本已填入資料 */
    IMPORT_COMPLETED_AT("importCompletedAt", isClearedWithLedger = true, isKeptWhenMovedAside = false),

    /** 匯入來源的資料集 checksum */
    IMPORT_SOURCE_CHECKSUM("importSourceChecksum", isClearedWithLedger = true, isKeptWhenMovedAside = false),

    /** 執行匯入的 App 版本 */
    IMPORT_APP_VERSION("importAppVersion", isClearedWithLedger = true, isKeptWhenMovedAside = false),

    /** 匯入的各類紀錄筆數 */
    IMPORT_ENTITY_COUNTS("importEntityCounts", isClearedWithLedger = true, isKeptWhenMovedAside = false),

    /** 最近一次匯入的結果 */
    IMPORT_LAST_OUTCOME("importLastOutcome", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 連續匯入失敗的次數 */
    IMPORT_CONSECUTIVE_FAILURES("importConsecutiveFailures", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 改以共用資料庫為主要來源的時間 */
    PRIMARY_SWITCHED_AT("primarySwitchedAt", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 切換當時的資料集 checksum */
    PRIMARY_SWITCH_CHECKSUM("primarySwitchChecksum", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 資料寫回 SwiftData、改回以它為主要來源的時間 */
    LANDED_AT("landedAt", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 寫回 SwiftData 已經試過的次數 */
    LANDING_ATTEMPT_COUNT("landingAttemptCount", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 寫回 SwiftData 之前的冷備份目錄名 */
    LANDING_BACKUP_NAME("landingBackupName", isClearedWithLedger = false, isKeptWhenMovedAside = false),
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

/**
 * 被移開的資料庫留下的遷移狀態，由 [MigrationStateRepository.insertMissing] 寫進新的資料庫
 *
 * 鍵與編號保持資料表的原樣，包含這個版本不認得的鍵：較新版本寫入的內容經過舊版本之後不可以遺失
 */
public class RetainedMigrationState internal constructor(
    internal val values: Map<String, String>,
    internal val issues: List<MigrationIssueRow>,
)
