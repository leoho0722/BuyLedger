package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlSchema
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/**
 * 第 1 版的 schema，用來建立升級之前的帳本，也代表只認得第 1 版的 App
 *
 * 比第 2 版多兩個資料表，其餘相同；和隨 build 發出的快照是否一致由 `FirstVersionSchemaTest` 確認
 */
internal class FirstVersionSchema : SqlSchema<QueryResult.Value<Unit>> by LedgerDatabase.Schema {

    /** 第 1 版 */
    override val version: Long = 1

    /**
     * 建立第 2 版的資料表，再加上第 1 版才有的兩個
     *
     * @param driver 空的資料庫
     * @return 建立完成
     */
    override fun create(driver: SqlDriver): QueryResult.Value<Unit> {
        LedgerDatabase.Schema.create(driver)
        driver.execute(
            identifier = null,
            sql = """
                CREATE TABLE MigrationMeta (
                    key TEXT NOT NULL PRIMARY KEY,
                    value TEXT NOT NULL
                )
            """.trimIndent(),
            parameters = 0,
        )
        driver.execute(
            identifier = null,
            sql = """
                CREATE TABLE MigrationIssue (
                    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                    createdAt INTEGER NOT NULL,
                    code TEXT NOT NULL,
                    entity TEXT NOT NULL,
                    reference TEXT NOT NULL,
                    detail TEXT NOT NULL
                )
            """.trimIndent(),
            parameters = 0,
        )
        return QueryResult.Unit
    }
}
