package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlCursor
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlPreparedStatement

/**
 * 文字含有 NUL 字元時讓讀寫失敗
 *
 * iOS 的驅動把文字當成以 NUL 結尾的字串：直接寫入會默默少掉後半段，直接查詢會查到只有前半段的另一筆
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
        binders = binders?.rejectingNul(),
    )

    /**
     * 執行查詢，綁定的文字含有 NUL 字元時失敗
     *
     * @param R 查詢結果的型別
     * @param identifier 快取陳述式用的識別值，`null` 時不快取
     * @param sql 要執行的 SQL
     * @param mapper 把資料列轉成結果的函式
     * @param parameters SQL 裡可綁定的參數數量
     * @param binders 執行前綁定參數值的函式，`null` 代表不綁定
     * @return [mapper] 的結果
     * @throws IllegalArgumentException 綁定的文字含有 NUL 字元時
     */
    override fun <R> executeQuery(
        identifier: Int?,
        sql: String,
        mapper: (SqlCursor) -> QueryResult<R>,
        parameters: Int,
        binders: (SqlPreparedStatement.() -> Unit)?,
    ): QueryResult<R> = driver.executeQuery(
        identifier = identifier,
        sql = sql,
        mapper = mapper,
        parameters = parameters,
        binders = binders?.rejectingNul(),
    )

    /**
     * 讓綁定參數的函式先檢查文字
     *
     * @return 綁定之前先檢查 NUL 字元的函式
     */
    private fun (SqlPreparedStatement.() -> Unit).rejectingNul(): SqlPreparedStatement.() -> Unit =
        { NulRejectingStatement(this).this@rejectingNul() }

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
