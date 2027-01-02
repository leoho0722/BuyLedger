package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlSchema
import app.cash.sqldelight.driver.native.inMemoryDriver
import co.touchlab.sqliter.DatabaseConfiguration
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/**
 * iOS 上的測試用資料庫連線工廠
 *
 * @param schema 建立與升級使用的 schema
 * @return 開啟真實 SQLite 檔案的 [DriverFactory]
 */
internal actual fun fileDriverFactory(schema: SqlSchema<QueryResult.Value<Unit>>): DriverFactory =
    NativeDriverFactory(schema)

/**
 * iOS 上的測試用資料庫連線工廠，每次開啟都是新的空資料庫，讀取 schema 版本一律是 0
 *
 * @return 只存在記憶體的 [DriverFactory]
 */
internal actual fun memoryDriverFactory(): DriverFactory = object : DriverFactory(LedgerDatabase.Schema) {

    override fun readSchemaVersion(location: LedgerStorageLocation): Long = 0

    override fun isIntact(location: LedgerStorageLocation): Boolean = true

    override fun indicatesDamage(error: Throwable): Boolean = false

    override fun open(location: LedgerStorageLocation): SqlDriver =
        inMemoryDriver(LedgerDatabase.Schema, DatabaseConfiguration.Extended(foreignKeyConstraints = true))
}
