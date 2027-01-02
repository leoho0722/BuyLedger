package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlCursor
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlPreparedStatement

/**
 * 可以讓指定的查詢失敗的連線，模擬讀取儲存裝置時出錯
 *
 * @property base 實際執行查詢的連線
 */
internal class FailingQueryDriver(private val base: SqlDriver) : SqlDriver by base {

    /** 以這段文字開頭的查詢會失敗；`null` 時都照常執行 */
    var failingSql: String? = null

    /** 已經失敗的次數 */
    var failureCount = 0
        private set

    /**
     * 查詢的文字以 [failingSql] 開頭時失敗，並把 [failureCount] 加一；其餘查詢交給 [base] 執行
     *
     * @param R 查詢結果的型別
     * @param identifier 查詢的識別碼，不失敗時原樣交給 [base]
     * @param sql 查詢的文字
     * @param mapper 把游標轉成結果的函式
     * @param parameters 參數的數量
     * @param binders 綁定參數的函式
     * @return 查詢的結果，與 [base] 相同
     * @throws IllegalStateException 查詢的文字以 [failingSql] 開頭時
     */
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
