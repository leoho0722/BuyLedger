package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlPreparedStatement

/**
 * 文字含有 NUL 字元時讓寫入失敗
 *
 * iOS 的驅動把文字當成以 NUL 結尾的字串，直接寫入會默默少掉後半段
 */
internal class NulRejectingDriver(private val driver: SqlDriver) : SqlDriver by driver {

    override fun execute(
        identifier: Int?,
        sql: String,
        parameters: Int,
        binders: (SqlPreparedStatement.() -> Unit)?,
    ): QueryResult<Long> = driver.execute(
        identifier = identifier,
        sql = sql,
        parameters = parameters,
        binders = binders?.let { bind -> { NulRejectingStatement(this).bind() } },
    )

    private class NulRejectingStatement(
        private val statement: SqlPreparedStatement,
    ) : SqlPreparedStatement by statement {

        override fun bindString(index: Int, string: String?) {
            require(string == null || '\u0000' !in string) { "第 ${index + 1} 個參數含有 NUL 字元" }
            statement.bindString(index, string)
        }
    }
}
