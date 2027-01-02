package com.leoho.buyledger.shared.data

import kotlin.time.Instant

/**
 * 遷移狀態可用的鍵
 *
 * 值是字串：時間是 epoch 毫秒，計數是整數，結構化的內容是 JSON
 *
 * @property storedValue 寫進資料庫的鍵
 * @property isClearedWithLedger 是否隨帳本一起清除
 * @property isKeptWhenMovedAside 移開資料庫後，新的資料庫是否沿用；描述舊資料庫內容或主要來源的鍵不沿用
 */
public enum class MigrationMetaKey(
    internal val storedValue: String,
    internal val isClearedWithLedger: Boolean,
    internal val isKeptWhenMovedAside: Boolean,
) {

    /** 匯入完成的時間；和以下兩個標記一樣，有其中一個就代表帳本已填入資料 */
    IMPORT_COMPLETED_AT("importCompletedAt", isClearedWithLedger = true, isKeptWhenMovedAside = false),

    /** 新安裝確認這台裝置沒有平台資料庫的時間，帳本從空白開始 */
    LEGACY_STORE_ABSENT("legacyStoreAbsent", isClearedWithLedger = true, isKeptWhenMovedAside = false),

    /** 使用者選擇以空白帳本開始的時間 */
    STARTED_EMPTY_AT("startedEmptyAt", isClearedWithLedger = true, isKeptWhenMovedAside = false),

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

    /** 改回以 SwiftData 為主要來源的時間；晚於退役的時間時，SwiftData 又是最新的資料 */
    LANDED_AT("landedAt", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 之前的版本把資料寫回 SwiftData 時試過的次數；留著代表那一次沒有完成 */
    LANDING_ATTEMPT_COUNT("landingAttemptCount", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 之前的版本寫回 SwiftData 之前的冷備份目錄名 */
    LANDING_BACKUP_NAME("landingBackupName", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 之前的版本寫回 SwiftData 停下的原因 (JSON) */
    LANDING_STOP("landingStop", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 停止寫回 SwiftData 的時間 */
    WRITE_BACK_STOPPED_AT("writeBackStoppedAt", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** SwiftData 退役的時間；退役之後不會自動匯入它的資料 */
    LEGACY_STORE_RETIRED_AT("legacyStoreRetiredAt", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** SwiftData 的資料截至哪個時間 */
    LEGACY_DATA_THROUGH("legacyDataThrough", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本第一次開始重做寫入的時間；和以下的統計一樣，記錄退役時刪除 */
    SHADOW_STARTED_AT("shadowStartedAt", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本重做寫入的次數 */
    SHADOW_WRITE_COUNT("shadowWriteCount", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本比對兩邊的次數 */
    SHADOW_CHECK_COUNT("shadowCheckCount", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本比對結果不符的次數 */
    SHADOW_MISMATCH_COUNT("shadowMismatchCount", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本有寫入沒有重做到的次數 */
    SHADOW_QUEUE_LOST_COUNT("shadowQueueLostCount", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 最近一次比對的時間；記錄退役時刪除 */
    SHADOW_LAST_CHECK_AT("shadowLastCheckAt", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 最近一次比對的結果；記錄退役時刪除 */
    SHADOW_LAST_CHECK_RESULT("shadowLastCheckResult", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本公式對照的次數 */
    FORMULA_CHECK_COUNT("formulaCheckCount", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本公式對照有不同的次數 */
    FORMULA_MISMATCH_COUNT("formulaMismatchCount", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本最近一次公式對照的時間 */
    FORMULA_LAST_CHECK_AT("formulaLastCheckAt", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本完成對齊的次數 */
    ALIGNMENT_COUNT("alignmentCount", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本最近一次把 SwiftData 對齊成相同內容的時間 */
    ALIGNMENT_LAST_AT("alignmentLastAt", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本最近一次對齊的筆數與備份名稱 */
    ALIGNMENT_LAST_RESULT("alignmentLastResult", isClearedWithLedger = false, isKeptWhenMovedAside = true),

    /** 之前的版本還沒完成的對齊使用的冷備份目錄名 */
    ALIGNMENT_BACKUP_NAME("alignmentBackupName", isClearedWithLedger = false, isKeptWhenMovedAside = false),

    /** 之前的版本記下兩邊都沒有照片檔的訂單編號 (JSON 陣列) */
    ORDERS_MISSING_PHOTOS("ordersMissingPhotos", isClearedWithLedger = true, isKeptWhenMovedAside = false),

    /**
     * 帳本和平台資料庫不一致，等待重建
     *
     * 值是標記當時的 [IMPORT_COMPLETED_AT] (沒有時為空字串)；不認得這個鍵的舊版重新匯入後兩者不同，標記視為過時
     */
    SHADOW_REBUILD_PENDING("shadowRebuildPending", isClearedWithLedger = true, isKeptWhenMovedAside = false),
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
 * 鍵保持資料表的原樣，包含這個版本不認得的鍵：較新版本寫入的內容經過舊版本之後不可以遺失
 *
 * @property values 要沿用的鍵與值
 * @property issues 全部的問題，依記錄的順序
 */
public class RetainedMigrationState internal constructor(
    internal val values: Map<String, String>,
    internal val issues: List<MigrationIssue>,
)
