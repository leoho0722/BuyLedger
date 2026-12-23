package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import java.util.Properties

internal actual fun fileDriverFactory(): DriverFactory = JdbcDriverFactory { "jdbc:sqlite:${it.databasePath}" }

internal actual fun memoryDriverFactory(): DriverFactory = JdbcDriverFactory { JdbcSqliteDriver.IN_MEMORY }

/** 以電腦上的 SQLite 執行，代替只能在 Android 執行的驅動 */
private class JdbcDriverFactory(private val url: (LedgerStorageLocation) -> String) : DriverFactory() {

    private val properties = Properties().apply {
        put("foreign_keys", "true")
        put("journal_mode", "WAL")
        put("synchronous", "FULL")
    }

    override fun readSchemaVersion(location: LedgerStorageLocation): Long {
        val driver = JdbcSqliteDriver(url(location), properties)
        return driver.executeQuery(
            identifier = null,
            sql = "PRAGMA user_version",
            mapper = { cursor ->
                cursor.next()
                QueryResult.Value(requireNotNull(cursor.getLong(0)))
            },
            parameters = 0,
        ).value
    }

    override fun open(location: LedgerStorageLocation): SqlDriver =
        JdbcSqliteDriver(url(location), properties, LedgerDatabase.Schema)
}
