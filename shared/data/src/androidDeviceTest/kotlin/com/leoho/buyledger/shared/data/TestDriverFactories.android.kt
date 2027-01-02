package com.leoho.buyledger.shared.data

import androidx.sqlite.db.SupportSQLiteDatabase
import androidx.test.platform.app.InstrumentationRegistry
import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlSchema
import app.cash.sqldelight.driver.android.AndroidSqliteDriver
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/**
 * 讀寫真實檔案的連線，使用正式的驅動與系統的 SQLite
 *
 * @param schema 建立與升級使用的 schema
 * @return 開啟真實 SQLite 檔案的 [AndroidDriverFactory]
 */
internal actual fun fileDriverFactory(schema: SqlSchema<QueryResult.Value<Unit>>): DriverFactory =
    AndroidDriverFactory(InstrumentationRegistry.getInstrumentation().targetContext, schema)

/**
 * 只存在記憶體的連線；每次開啟都是新的空資料庫，讀取 schema 版本一律是 0
 *
 * @return 不使用檔案的 [DriverFactory]，外鍵和 [AndroidDriverFactory] 一樣開啟
 */
internal actual fun memoryDriverFactory(): DriverFactory = object : DriverFactory(LedgerDatabase.Schema) {

    override fun readSchemaVersion(location: LedgerStorageLocation): Long = 0

    override fun isIntact(location: LedgerStorageLocation): Boolean = true

    override fun indicatesDamage(error: Throwable): Boolean = false

    override fun open(location: LedgerStorageLocation): SqlDriver = AndroidSqliteDriver(
        schema = LedgerDatabase.Schema,
        context = InstrumentationRegistry.getInstrumentation().targetContext,
        name = null,
        callback = object : AndroidSqliteDriver.Callback(LedgerDatabase.Schema) {

            override fun onConfigure(db: SupportSQLiteDatabase) {
                db.setForeignKeyConstraintsEnabled(true)
            }
        },
    )
}
