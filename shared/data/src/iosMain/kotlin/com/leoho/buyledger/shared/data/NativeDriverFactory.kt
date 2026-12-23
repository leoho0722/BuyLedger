package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.native.NativeSqliteDriver
import co.touchlab.sqliter.DatabaseConfiguration
import co.touchlab.sqliter.DatabaseConnection
import co.touchlab.sqliter.JournalMode
import co.touchlab.sqliter.NO_VERSION_CHECK
import co.touchlab.sqliter.SynchronousFlag
import co.touchlab.sqliter.createDatabaseManager
import co.touchlab.sqliter.getVersion
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/** iOS 的資料庫連線 */
public class NativeDriverFactory : DriverFactory() {

    override fun readSchemaVersion(location: LedgerStorageLocation): Long {
        // 檔案毀損時建立連線的函式會丟出例外，已開啟的連線要從這裡取得才關得掉
        var openedConnection: DatabaseConnection? = null
        val configuration = DatabaseConfiguration(
            name = LedgerStorageLocation.DATABASE_NAME,
            version = NO_VERSION_CHECK,
            create = {},
            // 和 `open` 相同，讀取版本才不會改變檔案的日誌模式
            journalMode = JournalMode.WAL,
            extendedConfig = DatabaseConfiguration.Extended(basePath = location.databaseDirectory),
            lifecycleConfig = DatabaseConfiguration.Lifecycle(onCreateConnection = { openedConnection = it }),
        )
        try {
            return createDatabaseManager(configuration).createSingleThreadedConnection().getVersion().toLong()
        } finally {
            openedConnection?.close()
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
                        synchronousFlag = SynchronousFlag.FULL,
                    ),
                    lifecycleConfig = DatabaseConfiguration.Lifecycle(
                        // Apple 平台的 `fsync` 只送到裝置的快取，斷電時仍會遺失
                        onCreateConnection = { it.rawExecSql("PRAGMA fullfsync = 1") },
                    ),
                )
            },
        ),
    )
}
