package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.native.NativeSqliteDriver
import co.touchlab.sqliter.DatabaseConfiguration
import co.touchlab.sqliter.JournalMode
import co.touchlab.sqliter.NO_VERSION_CHECK
import co.touchlab.sqliter.createDatabaseManager
import co.touchlab.sqliter.getVersion
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/** iOS 的資料庫連線 */
public class NativeDriverFactory : DriverFactory() {

    override fun readSchemaVersion(location: LedgerStorageLocation): Long {
        val configuration = DatabaseConfiguration(
            name = LedgerStorageLocation.DATABASE_NAME,
            version = NO_VERSION_CHECK,
            create = {},
            // 和 `open` 相同，讀取版本才不會改變檔案的日誌模式
            journalMode = JournalMode.WAL,
            extendedConfig = DatabaseConfiguration.Extended(basePath = location.databaseDirectory),
        )
        val connection = createDatabaseManager(configuration).createSingleThreadedConnection()
        try {
            return connection.getVersion().toLong()
        } finally {
            connection.close()
        }
    }

    override fun open(location: LedgerStorageLocation): SqlDriver = NulRejectingDriver(
        NativeSqliteDriver(
            schema = LedgerDatabase.Schema,
            name = LedgerStorageLocation.DATABASE_NAME,
            onConfiguration = { configuration ->
                configuration.copy(
                    journalMode = JournalMode.WAL,
                    extendedConfig = DatabaseConfiguration.Extended(
                        foreignKeyConstraints = true,
                        basePath = location.databaseDirectory,
                    ),
                )
            },
        ),
    )
}
