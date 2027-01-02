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
import co.touchlab.sqliter.interop.SQLiteExceptionErrorCode
import co.touchlab.sqliter.interop.SqliteErrorType
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/** iOS 的資料庫連線 */
public class NativeDriverFactory : DriverFactory() {

    /**
     * 讀取資料庫檔案記錄的 schema 版本
     *
     * 呼叫前檔案必須存在；讀取時不檢查版本，也不建立資料表
     *
     * @param location 共用資料庫與照片的位置
     * @return schema 版本，從未建立過 schema 時為 0
     * @throws Exception 檔案讀不出來時
     */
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

    /**
     * 開啟資料庫，沒有 schema 時建立、版本較舊時升級
     *
     * 開啟 WAL 與外鍵檢查，提交時完整寫進儲存裝置
     *
     * @param location 共用資料庫與照片的位置
     * @return 以 [NulRejectingDriver] 包住的連線
     */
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

    /**
     * 以 SQLite 的錯誤代碼判斷檔案是否毀損
     *
     * @param error 開啟或讀取時丟出的例外
     * @return 例外或它的原因帶有 `SQLITE_CORRUPT` 或 `SQLITE_NOTADB` 時為 `true`
     */
    override fun indicatesDamage(error: Throwable): Boolean = generateSequence(error) { it.cause }
        .filterIsInstance<SQLiteExceptionErrorCode>()
        .any { it.errorType == SqliteErrorType.SQLITE_CORRUPT || it.errorType == SqliteErrorType.SQLITE_NOTADB }
}
