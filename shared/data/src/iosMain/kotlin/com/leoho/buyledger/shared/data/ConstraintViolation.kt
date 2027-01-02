package com.leoho.buyledger.shared.data

import co.touchlab.sqliter.interop.SQLiteExceptionErrorCode
import co.touchlab.sqliter.interop.SqliteErrorType

/** 是否因為違反資料表的限制而失敗，例如編號或名稱重複 */
public val PersistenceFailure.SaveFailed.isConstraintViolation: Boolean
    get() = generateSequence(cause) { it.cause }
        .filterIsInstance<SQLiteExceptionErrorCode>()
        .any { it.errorType == SqliteErrorType.SQLITE_CONSTRAINT }
