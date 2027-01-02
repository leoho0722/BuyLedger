package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.AfterVersion
import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlSchema
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/**
 * 比 [LedgerDatabase.Schema] 新一版的 schema，用來測試升級
 *
 * @property failure 升級途中丟出的例外，丟出之前已經刪除全部訂單；`null` 時升級成功
 */
internal class NextVersionSchema(private val failure: Exception? = null) :
    SqlSchema<QueryResult.Value<Unit>> by LedgerDatabase.Schema {

    /** 目前的版本加一 */
    override val version: Long = LedgerDatabase.Schema.version + 1

    /**
     * 新增一個資料表，要失敗時再刪除全部訂單並丟出例外
     *
     * @param driver 正在升級的連線
     * @param oldVersion 檔案的版本
     * @param newVersion 升級後的版本
     * @param callbacks 每個版本升級之後的工作，這裡不使用
     * @return 升級完成
     */
    override fun migrate(
        driver: SqlDriver,
        oldVersion: Long,
        newVersion: Long,
        vararg callbacks: AfterVersion,
    ): QueryResult.Value<Unit> {
        driver.execute(null, "CREATE TABLE NextVersion (id TEXT NOT NULL PRIMARY KEY)", 0)
        failure?.let {
            driver.execute(null, "DELETE FROM LedgerOrder", 0)
            throw it
        }
        return QueryResult.Unit
    }
}
