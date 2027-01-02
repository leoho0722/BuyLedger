package com.leoho.buyledger.shared.data

import co.touchlab.sqliter.interop.SQLiteExceptionErrorCode

/** 失敗原因的代碼，寫進系統紀錄供診斷；不含例外的訊息，它可能帶有路徑或資料的內容 */
public val PersistenceFailure.diagnosticCode: String
    get() = when (this) {
        PersistenceFailure.DatabaseUnavailable -> "databaseUnavailable"
        is PersistenceFailure.DataCorruption -> "dataCorruption"
        is PersistenceFailure.UnstorableValue -> "unstorableValue"
        is PersistenceFailure.PhotoCorruption -> "photoCorruption"
        is PersistenceFailure.PhotoContentMismatch -> "photoContentMismatch"
        is PersistenceFailure.FetchFailed -> cause.diagnosticCode
        is PersistenceFailure.SaveFailed -> cause.diagnosticCode
    }

/** SQLite 回報的錯誤代碼，例如空間不足時的 `SQLITE_FULL`；不是 SQLite 的錯誤時是例外的類別名稱 */
private val Throwable.diagnosticCode: String
    get() = generateSequence(this) { it.cause }
        .filterIsInstance<SQLiteExceptionErrorCode>()
        .firstOrNull()
        ?.errorType
        ?.name
        ?: this::class.simpleName
        ?: "unknown"
