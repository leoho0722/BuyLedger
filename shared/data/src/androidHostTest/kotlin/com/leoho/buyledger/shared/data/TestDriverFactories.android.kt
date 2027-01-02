package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import java.sql.SQLException
import java.util.Properties

/**
 * 讀寫真實檔案的連線，以電腦上的 SQLite 執行
 *
 * @return 以 `jdbc:sqlite:` 加上資料庫路徑開啟的 [DriverFactory]
 */
internal actual fun fileDriverFactory(): DriverFactory = JdbcDriverFactory { "jdbc:sqlite:${it.databasePath}" }

/**
 * 只存在記憶體的連線；每次開啟都是新的空資料庫
 *
 * @return 使用 `JdbcSqliteDriver.IN_MEMORY` 的 [DriverFactory]
 */
internal actual fun memoryDriverFactory(): DriverFactory = JdbcDriverFactory { JdbcSqliteDriver.IN_MEMORY }

/**
 * 以電腦上的 SQLite 執行，代替只能在 Android 執行的驅動
 *
 * @property url 由儲存位置算出 JDBC 網址的函式
 */
private class JdbcDriverFactory(private val url: (LedgerStorageLocation) -> String) : DriverFactory() {

    /** 連線設定，和 [AndroidDriverFactory] 一樣開啟外鍵與 WAL，同步模式為 `FULL` */
    private val properties = Properties().apply {
        put("foreign_keys", "true")
        put("journal_mode", "WAL")
        put("synchronous", "FULL")
    }

    /**
     * 以 `PRAGMA user_version` 讀取 schema 版本，檔案讀不出來時丟出例外
     *
     * @param location 資料庫與照片的位置
     * @return 檔案記錄的版本，從未建立過 schema 時為 0
     * @throws IllegalArgumentException 版本的查詢結果是 `NULL` 時
     */
    override fun readSchemaVersion(location: LedgerStorageLocation): Long {
        val driver = JdbcSqliteDriver(url(location), properties)
        return driver
            .executeQuery(
                identifier = null,
                sql = "PRAGMA user_version",
                mapper = { cursor ->
                    cursor.next()
                    QueryResult.Value(requireNotNull(cursor.getLong(0)))
                },
                parameters = 0,
            ).value
    }

    /**
     * 以 [LedgerDatabase.Schema] 開啟連線，沒有 schema 時建立、版本較舊時升級
     *
     * @param location 資料庫與照片的位置
     * @return 這個位置的資料庫驅動
     */
    override fun open(location: LedgerStorageLocation): SqlDriver =
        JdbcSqliteDriver(url(location), properties, LedgerDatabase.Schema)

    /**
     * 以 SQLite 的錯誤代碼判斷檔案是否毀損
     *
     * @param error 開啟或讀取時丟出的例外
     * @return 例外或它的原因帶有 `SQLITE_CORRUPT` 或 `SQLITE_NOTADB` 時為 `true`
     */
    override fun indicatesDamage(error: Throwable): Boolean =
        generateSequence(error) { it.cause }.filterIsInstance<SQLException>().any { it.errorCode in DAMAGE_CODES }

    /** SQLite 的錯誤代碼 */
    private companion object {

        /** `SQLITE_CORRUPT` 與 `SQLITE_NOTADB` */
        val DAMAGE_CODES = setOf(11, 26)
    }
}
