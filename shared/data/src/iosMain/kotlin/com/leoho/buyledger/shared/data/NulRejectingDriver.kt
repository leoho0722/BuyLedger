package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlPreparedStatement

/**
 * 文字含有 NUL 字元時讓寫入失敗
 *
 * iOS 的驅動把文字當成以 NUL 結尾的字串，直接寫入會默默少掉後半段
 *
 * @property driver 實際執行 SQL 的驅動
 */
internal class NulRejectingDriver(private val driver: SqlDriver) : SqlDriver by driver {

    /**
     * 執行不回傳資料列的 SQL，綁定的文字含有 NUL 字元時失敗
     *
     * @param identifier 快取陳述式用的識別值，`null` 時不快取
     * @param sql 要執行的 SQL
     * @param parameters SQL 裡可綁定的參數數量
     * @param binders 執行前綁定參數值的函式，`null` 代表不綁定
     * @return 新增、更新或刪除的列數
     * @throws IllegalArgumentException 綁定的文字含有 NUL 字元時
     */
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

    /**
     * 綁定文字前檢查 NUL 字元的陳述式
     *
     * @property statement 實際綁定參數的陳述式
     */
    private class NulRejectingStatement(
        private val statement: SqlPreparedStatement,
    ) : SqlPreparedStatement by statement {

        /**
         * 綁定文字參數
         *
         * @param index 參數的位置，從 0 起算
         * @param string 要綁定的文字，`null` 代表 SQL 的 `NULL`
         * @throws IllegalArgumentException 文字含有 NUL 字元時
         */
        override fun bindString(index: Int, string: String?) {
            require(string == null || '\u0000' !in string) { "第 ${index + 1} 個參數含有 NUL 字元" }
            statement.bindString(index, string)
        }
    }
}
