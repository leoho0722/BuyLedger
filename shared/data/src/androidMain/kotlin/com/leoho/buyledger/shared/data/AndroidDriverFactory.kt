package com.leoho.buyledger.shared.data

import android.content.Context
import android.database.DatabaseUtils
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseCorruptException
import androidx.sqlite.db.SupportSQLiteDatabase
import androidx.sqlite.db.framework.FrameworkSQLiteOpenHelperFactory
import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlSchema
import app.cash.sqldelight.driver.android.AndroidSqliteDriver
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import java.io.File

/**
 * Android 的資料庫連線
 *
 * @property context 開啟資料庫使用的 Android context
 * @param schema 建立與升級資料庫使用的 schema
 */
public class AndroidDriverFactory internal constructor(
    private val context: Context,
    schema: SqlSchema<QueryResult.Value<Unit>>,
) : DriverFactory(schema) {

    /**
     * 使用目前版本的 schema
     *
     * @param context 開啟資料庫使用的 Android context
     */
    public constructor(context: Context) : this(context, LedgerDatabase.Schema)

    /**
     * 以 [SQLiteDatabase] 讀取資料庫檔案記錄的 schema 版本
     *
     * @param location 資料庫與照片的位置
     * @return 檔案記錄的版本，從未建立過 schema 時為 0
     * @throws Exception 檔案讀不出來時
     */
    override fun readSchemaVersion(location: LedgerStorageLocation): Long =
        openUnchanged(location).use { it.version.toLong() }

    /**
     * 以唯讀的連線執行 `quick_check`
     *
     * @param location 資料庫與照片的位置，檔案必須存在
     * @return 每一頁都讀得出來時為 `true`
     * @throws Exception 檔案讀不出來，或檢查沒有執行完時
     */
    override fun isIntact(location: LedgerStorageLocation): Boolean =
        openUnchanged(location).use { DatabaseUtils.stringForQuery(it, "PRAGMA quick_check(1)", null) == "ok" }

    /**
     * 確認既有的檔案沒有毀損，再以 [AndroidSqliteDriver] 開啟資料庫
     *
     * 裝置的語言和上次開啟時不同的話，系統會在開啟時把新的語言寫進檔案，所以要先檢查，毀損的檔案才不會改變
     *
     * 連線設定與毀損的處理由 [LedgerDatabaseCallback] 決定
     *
     * @param location 資料庫與照片的位置
     * @return 資料庫驅動
     * @throws SQLiteDatabaseCorruptException 既有的檔案毀損時
     */
    override fun open(location: LedgerStorageLocation): SqlDriver {
        // 還沒有內容的檔案由系統建立
        if (File(location.databasePath).length() > 0 && !isIntact(location)) {
            throw SQLiteDatabaseCorruptException("quick_check 沒有通過")
        }
        return AndroidSqliteDriver(
            schema = schema,
            context = context,
            name = location.databasePath,
            factory = { configuration ->
                // 沒有先指定時，系統開啟後會換成別的日誌模式，之後才換回 WAL，每次開啟都改寫檔案
                FrameworkSQLiteOpenHelperFactory().create(configuration).apply { setWriteAheadLoggingEnabled(true) }
            },
            callback = LedgerDatabaseCallback(schema),
        )
    }

    /**
     * 系統把 `SQLITE_CORRUPT` 與 `SQLITE_NOTADB` 都轉成 [SQLiteDatabaseCorruptException]，其他錯誤各有自己的類別
     *
     * @param error 開啟或讀取時丟出的例外
     * @return 例外或它的原因是 [SQLiteDatabaseCorruptException] 時為 `true`
     */
    override fun indicatesDamage(error: Throwable): Boolean =
        generateSequence(error) { it.cause }.any { it is SQLiteDatabaseCorruptException }

    /**
     * 開啟只用來檢查的連線，關閉之後資料庫檔案與 `-wal` 的內容都不變，但可能多出空的 `-wal` 與 `-shm`
     *
     * 第一次建立時在寫入檔頭的途中中斷是例外：`-journal` 還有內容，唯讀的連線打不開，要用可寫的連線讓 SQLite 復原；
     * 這時還沒有使用 WAL，也還沒有帳本的內容
     *
     * @param location 資料庫與照片的位置，檔案必須存在
     * @return 由呼叫端關閉的連線
     */
    private fun openUnchanged(location: LedgerStorageLocation): SQLiteDatabase {
        val needsRecovery = File("${location.databasePath}-journal").length() > 0
        val access = if (needsRecovery) {
            // 日誌模式和 `open` 相同
            SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING
        } else {
            // 可寫的連線在關閉時會把 WAL 併入資料庫檔案，毀損或較新版本的檔案會因此改變
            SQLiteDatabase.OPEN_READONLY
        }
        // 帳本不使用依語言排序的功能，關閉它才不會寫入裝置的語言
        val flags = access or SQLiteDatabase.NO_LOCALIZED_COLLATORS
        // 不指定時，系統發現檔案毀損會刪除它
        return SQLiteDatabase.openDatabase(location.databasePath, null, flags) {}
    }

    /**
     * 開啟資料庫時套用連線設定，並避免毀損的檔案被刪除
     *
     * @param schema 建立與升級資料庫使用的 schema
     */
    private class LedgerDatabaseCallback(schema: SqlSchema<QueryResult.Value<Unit>>) :
        AndroidSqliteDriver.Callback(schema) {

        /**
         * 開啟外鍵檢查，並把同步模式設為 `FULL`；WAL 在建立連線時已經開啟
         *
         * @param db 正在開啟的資料庫
         */
        override fun onConfigure(db: SupportSQLiteDatabase) {
            db.setForeignKeyConstraintsEnabled(true)
            // 系統在 WAL 模式預設是 NORMAL
            db.execPerConnectionSQL("PRAGMA synchronous = FULL", null)
        }

        /**
         * 不呼叫上層的實作：它會刪除資料庫檔案
         *
         * @param db 毀損的資料庫
         */
        override fun onCorruption(db: SupportSQLiteDatabase) = Unit
    }
}
