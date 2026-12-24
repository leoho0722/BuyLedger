package com.leoho.buyledger.shared.data

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import androidx.sqlite.db.SupportSQLiteDatabase
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.android.AndroidSqliteDriver
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/**
 * Android 的資料庫連線
 *
 * @property context 開啟資料庫使用的 Android context
 */
public class AndroidDriverFactory(private val context: Context) : DriverFactory() {

    /**
     * 以 [SQLiteDatabase] 讀取資料庫檔案記錄的 schema 版本
     *
     * @param location 資料庫與照片的位置
     * @return 檔案記錄的版本，從未建立過 schema 時為 0
     * @throws Exception 檔案讀不出來時
     */
    override fun readSchemaVersion(location: LedgerStorageLocation): Long {
        // 和 `open` 相同，讀取版本才不會改變檔案的日誌模式
        val flags = SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING
        // 不指定時，系統發現檔案毀損會刪除它
        return SQLiteDatabase.openDatabase(location.databasePath, null, flags) {}
            .use { it.version.toLong() }
    }

    /**
     * 以 [AndroidSqliteDriver] 開啟資料庫，連線設定與毀損的處理由 [LedgerDatabaseCallback] 決定
     *
     * @param location 資料庫與照片的位置
     * @return 資料庫驅動
     */
    override fun open(location: LedgerStorageLocation): SqlDriver = AndroidSqliteDriver(
        schema = LedgerDatabase.Schema,
        context = context,
        name = location.databasePath,
        callback = LedgerDatabaseCallback(),
    )

    /** 開啟資料庫時套用連線設定，並避免毀損的檔案被刪除 */
    private class LedgerDatabaseCallback : AndroidSqliteDriver.Callback(LedgerDatabase.Schema) {

        /**
         * 開啟外鍵檢查與 WAL，並把同步模式設為 `FULL`
         *
         * @param db 正在開啟的資料庫
         */
        override fun onConfigure(db: SupportSQLiteDatabase) {
            db.setForeignKeyConstraintsEnabled(true)
            db.enableWriteAheadLogging()
            // 系統在 WAL 模式預設是 NORMAL；開啟 WAL 時會重設，所以要在它之後設定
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
