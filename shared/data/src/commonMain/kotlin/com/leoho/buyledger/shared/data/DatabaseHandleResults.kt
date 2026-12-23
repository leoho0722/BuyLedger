package com.leoho.buyledger.shared.data

/** [DatabaseHandle.openExisting] 的結果 */
public sealed interface OpenDatabaseResult {

    /** 已開啟，並確認可以讀取 */
    public data object Opened : OpenDatabaseResult

    /** 檔案不存在，或檔案裡從未建立過 schema */
    public data object Missing : OpenDatabaseResult

    /**
     * 檔案由較新版本的 App 寫入，沒有開啟
     *
     * @property version 檔案的 schema 版本
     */
    public data class NewerSchema(val version: Long) : OpenDatabaseResult

    /**
     * 檔案毀損，或升級失敗
     *
     * @property cause 原本的例外
     */
    public data class Unreadable(val cause: Throwable) : OpenDatabaseResult

    /** 已經開啟，沒有做任何事 */
    public data object AlreadyOpen : OpenDatabaseResult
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

/** [DatabaseHandle.quickCheck] 的結果 */
public enum class QuickCheckResult {

    /** 沒有發現毀損 */
    PASSED,

    /** 資料庫毀損 */
    DAMAGED,

    /** 資料庫沒有開啟 */
    DATABASE_UNAVAILABLE,
}
