package com.leoho.buyledger.shared.data

/** [DatabaseHandle.openExisting] 的結果 */
public sealed interface OpenDatabaseResult {

    /** 已開啟，並確認可以讀取 */
    public data object Opened : OpenDatabaseResult

    /** 檔案不存在或從未建立過 schema，而且沒有內容遺失的跡象 */
    public data object Missing : OpenDatabaseResult

    /**
     * 檔案不存在或沒有 schema，但照片或 `-wal` 的內容還在，代表原本的內容不見了
     *
     * 建立到一半被中斷不會變成這樣。[DatabaseHandle.create] 仍會接受這種位置，要不要先保留它由平台決定
     */
    public data object ContentLost : OpenDatabaseResult

    /**
     * 檔案由較新版本的 App 寫入，沒有開啟
     *
     * @property version 檔案的 schema 版本
     */
    public data class NewerSchema(val version: Long) : OpenDatabaseResult

    /**
     * 檔案存在但沒有開啟
     *
     * @property reason 檔案確定毀損、只是這次沒有開啟，或升級沒有完成
     * @property cause 原本的例外；檢查執行完而沒有通過時為 `null`
     */
    public data class Unreadable(val reason: UnreadableReason, val cause: Throwable?) : OpenDatabaseResult

    /** 已經開啟，沒有做任何事 */
    public data object AlreadyOpen : OpenDatabaseResult
}

/** 既有的檔案沒有開啟的原因 */
public enum class UnreadableReason {

    /** SQLite 回報檔案的內容不正確，再試一次也打不開 */
    DAMAGED,

    /** 沒有判定檔案毀損，例如空間不足、讀寫錯誤或檔案被鎖住；再試一次可能會成功 */
    NOT_OPENED,

    /** 檔案沒有毀損，但 schema 沒有升級完成；檔案維持原本的版本與內容 */
    NOT_UPGRADED,
}

/** [DatabaseHandle.create] 的結果 */
public sealed interface CreateDatabaseResult {

    /** 已建立並開啟 */
    public data object Created : CreateDatabaseResult

    /** 已有資料庫，或檔案讀不出來；沒有更動它 */
    public data object AlreadyExists : CreateDatabaseResult

    /**
     * 建立失敗
     *
     * @property cause 原本的例外
     */
    public data class Failed(val cause: Throwable) : CreateDatabaseResult

    /** 已經開啟，沒有做任何事 */
    public data object AlreadyOpen : CreateDatabaseResult
}

/** [DatabaseHandle.checkIntegrity] 的結果 */
public enum class IntegrityCheckResult {

    /** 沒有發現毀損 */
    PASSED,

    /** 檢查結果不是正常，或 SQLite 在檢查途中回報檔案毀損 */
    DAMAGED,

    /** 因為毀損以外的原因沒有檢查完，例如讀寫錯誤；檔案沒有被判定毀損 */
    NOT_COMPLETED,

    /** 資料庫沒有開啟 */
    DATABASE_UNAVAILABLE,
}
