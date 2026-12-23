package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlCursor
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlPreparedStatement

/** 可以讓指定的查詢失敗的連線，模擬讀取儲存裝置時出錯 */
internal class FailingQueryDriver(private val base: SqlDriver) : SqlDriver by base {

    /** 以這段文字開頭的查詢會失敗；`null` 時都照常執行 */
    var failingSql: String? = null

    /** 已經失敗的次數 */
    var failureCount = 0
        private set

    override fun <R> executeQuery(
        identifier: Int?,
        sql: String,
        mapper: (SqlCursor) -> QueryResult<R>,
        parameters: Int,
        binders: (SqlPreparedStatement.() -> Unit)?,
    ): QueryResult<R> {
        if (failingSql?.let(sql::startsWith) == true) {
            failureCount += 1
            error("無法讀取")
        }
        return base.executeQuery(identifier, sql, mapper, parameters, binders)
    }
}
