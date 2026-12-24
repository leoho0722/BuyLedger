package com.leoho.buyledger.shared.migration

/**
 * 一次匯入的結果
 *
 * @property code 寫進遷移狀態的代碼
 * @property isCountedAsFailure 是否算進連續失敗的次數；共用資料庫打不開或拒絕清空時不算
 */
public enum class ImportOutcome(internal val code: String, internal val isCountedAsFailure: Boolean) {

    /** 完成，兩邊的內容相同 */
    COMPLETED("completed", isCountedAsFailure = false),

    /** 共用資料庫打不開，也沒有建立 */
    LEDGER_UNAVAILABLE("ledgerUnavailable", isCountedAsFailure = false),

    /** 共用資料庫有只存在那裡的資料，拒絕清空 */
    CLEAR_REFUSED("clearRefused", isCountedAsFailure = false),

    /** 匯入前的掃描發現要由使用者處理的資料 */
    ANOMALIES_FOUND("anomaliesFound", isCountedAsFailure = true),

    /** 平台沒有讀出全部的資料 */
    EXPORT_FAILED("exportFailed", isCountedAsFailure = true),

    /** 有一張照片沒有放進照片目錄 */
    PHOTO_FAILED("photoFailed", isCountedAsFailure = true),

    /** 有一個欄位的值讀不懂，或超出能保存的範圍 */
    INVALID_VALUE("invalidValue", isCountedAsFailure = true),

    /** 違反資料表的限制，例如編號或名稱重複 */
    CONSTRAINT_VIOLATION("constraintViolation", isCountedAsFailure = true),

    /** 寫入共用資料庫失敗 */
    WRITE_FAILED("writeFailed", isCountedAsFailure = true),

    /** 寫入之後讀不出來，無法比對 */
    CHECKSUM_UNAVAILABLE("checksumUnavailable", isCountedAsFailure = true),

    /** 寫入之後兩邊的內容不同 */
    CHECKSUM_MISMATCH("checksumMismatch", isCountedAsFailure = true),
}

/**
 * 平台中止匯入的原因
 *
 * @property outcome 中止時的匯入結果
 */
public enum class ImportAbortReason(internal val outcome: ImportOutcome) {

    /** 掃描發現要由使用者處理的資料 */
    ANOMALIES(ImportOutcome.ANOMALIES_FOUND),

    /** 沒有讀出全部的資料 */
    EXPORT(ImportOutcome.EXPORT_FAILED),
}
