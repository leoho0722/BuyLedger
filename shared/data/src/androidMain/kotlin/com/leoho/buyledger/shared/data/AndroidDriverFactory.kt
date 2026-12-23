package com.leoho.buyledger.shared.data

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import androidx.sqlite.db.SupportSQLiteDatabase
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.android.AndroidSqliteDriver
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/** Android 的資料庫連線 */
public class AndroidDriverFactory(private val context: Context) : DriverFactory() {

    override fun readSchemaVersion(location: LedgerStorageLocation): Long {
        // 和 `open` 相同，讀取版本才不會改變檔案的日誌模式
        val flags = SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING
        // 不指定時，系統發現檔案毀損會刪除它
        return SQLiteDatabase.openDatabase(location.databasePath, null, flags) {}
            .use { it.version.toLong() }
    }

    override fun open(location: LedgerStorageLocation): SqlDriver = AndroidSqliteDriver(
        schema = LedgerDatabase.Schema,
        context = context,
        name = location.databasePath,
        callback = LedgerDatabaseCallback(),
    )

    private class LedgerDatabaseCallback : AndroidSqliteDriver.Callback(LedgerDatabase.Schema) {

        override fun onConfigure(db: SupportSQLiteDatabase) {
            db.setForeignKeyConstraintsEnabled(true)
            db.enableWriteAheadLogging()
            // 系統在 WAL 模式預設是 NORMAL；開啟 WAL 時會重設，所以要在它之後設定
            db.execPerConnectionSQL("PRAGMA synchronous = FULL", null)
        }

        /** 不呼叫上層的實作：它會刪除資料庫檔案 */
        override fun onCorruption(db: SupportSQLiteDatabase) = Unit
    }
}
