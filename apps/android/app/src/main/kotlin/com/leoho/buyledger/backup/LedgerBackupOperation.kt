package com.leoho.buyledger.backup

import android.database.DatabaseUtils
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseCorruptException
import android.database.sqlite.SQLiteException
import android.util.Log
import com.leoho.buyledger.platform.LedgerPaths
import java.io.File
import java.io.IOException

/**
 * 系統的一次備份：交出檔案之前確認帳本資料庫完整
 *
 * 系統備份一次會呼叫 [backUp] 兩次：第一次只計算大小，傳輸端接受之後，第二次才交出檔案。
 * 資料庫只在第一次呼叫時檢查，每次備份都要使用新的物件
 *
 * @property paths 帳本的位置，可以還沒有任何檔案
 * @property openedRecord 開啟過帳本的紀錄，存在而沒有資料庫檔案時代表帳本不見了
 */
class LedgerBackupOperation(private val paths: LedgerPaths, private val openedRecord: File) {

    /** 帳本的資料庫檔案 */
    private val databaseFile: File = paths.databaseFile

    // 系統每次呼叫的執行緒不一定相同，所以狀態是 `@Volatile`

    /** 資料庫已經可以備份，第二次呼叫時不再檢查 */
    @Volatile
    private var isDatabaseReady = false

    /**
     * 確認資料庫完整之後交出檔案；還沒有帳本時直接交出
     *
     * 計算大小時丟出例外，算出的大小就是 0，由傳輸端拒絕這次備份
     *
     * @param handOverFiles 計算大小或交出檔案，由系統的實作執行
     * @throws LedgerBackupAbortedException 資料庫毀損、沒有內容或不見了時；沒有交出檔案，也沒有修改資料庫檔案
     * @throws SQLiteException 因為毀損以外的原因無法檢查資料庫時；沒有交出檔案
     * @throws IOException [handOverFiles] 失敗時
     */
    @Throws(IOException::class)
    fun backUp(handOverFiles: () -> Unit) {
        if (!isDatabaseReady) {
            prepareDatabase()
            isDatabaseReady = true
        }
        handOverFiles()
    }

    /**
     * 確認資料庫完整，再把 WAL 併入資料庫檔案
     *
     * @throws LedgerBackupAbortedException 資料庫毀損、沒有內容或不見了時
     * @throws SQLiteException 因為毀損以外的原因無法檢查時
     */
    private fun prepareDatabase() {
        if (!databaseFile.exists()) {
            if (openedRecord.exists() || hasLeftovers()) abort(IOException("資料庫檔案不見了"))
            return
        }
        // SQLite 把空的檔案當成正常的空資料庫，開啟時還會刪除 `-wal`，所以先看大小
        if (databaseFile.length() == 0L) abort(IOException("資料庫檔案是空的"))
        try {
            checkIntegrity()
            checkpoint()
        } catch (error: SQLiteDatabaseCorruptException) {
            abort(error)
        }
    }

    /**
     * 沒有資料庫檔案時，檢查帳本的其他檔案還在不在；還在代表帳本不見了，而不是還沒有建立
     *
     * @return 有照片、讀不到照片目錄，或 `-wal` 有內容時為 `true`
     */
    private fun hasLeftovers(): Boolean {
        val photos = paths.photosDirectory.listFiles()
        val hasPhotos = photos?.any(File::isFile) ?: paths.photosDirectory.exists()
        return hasPhotos || File("${databaseFile.path}-wal").length() > 0
    }

    /**
     * 中止這次備份
     *
     * @param cause 資料庫不可以備份的原因
     * @throws LedgerBackupAbortedException 每次都丟出
     */
    private fun abort(cause: Exception): Nothing = throw LedgerBackupAbortedException(cause)

    /**
     * 檢查資料庫檔案，不修改它
     *
     * @throws SQLiteDatabaseCorruptException 檔案毀損，或從來沒有寫入帳本的資料表時
     * @throws SQLiteException 因為其他原因無法檢查時
     */
    private fun checkIntegrity() {
        // 可以寫入的連線在關閉時會把 WAL 併入資料庫檔案，毀損的檔案會因此改變
        openDatabase(SQLiteDatabase.OPEN_READONLY).use { database ->
            val report = DatabaseUtils.stringForQuery(database, "PRAGMA quick_check(1)", null)
            if (report != "ok") throw SQLiteDatabaseCorruptException("quick_check 沒有通過")
            // 版本和資料表在同一個交易寫入，版本是 0 就沒有帳本
            if (database.version == 0) throw SQLiteDatabaseCorruptException("資料庫沒有內容")
        }
    }

    /**
     * 把 WAL 併入資料庫檔案並清空；沒有完成時只寫入系統 log，因為 `-wal` 會和資料庫檔案一起備份
     *
     * @throws SQLiteDatabaseCorruptException 檔案毀損時
     */
    private fun checkpoint() {
        try {
            // 不要求 WAL 時，系統會在開啟時改變檔案的日誌模式
            openDatabase(SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING).use {
                // 第一欄是 1 時代表被其他連線擋住，沒有全部併入
                if (DatabaseUtils.longForQuery(it, "PRAGMA wal_checkpoint(TRUNCATE)", null) != 0L) {
                    Log.w(TAG, "其他連線使 WAL 沒有全部併入資料庫檔案")
                }
            }
        } catch (error: SQLiteDatabaseCorruptException) {
            throw error
        } catch (error: SQLiteException) {
            Log.w(TAG, "無法把 WAL 併入資料庫檔案：${error.javaClass.simpleName}")
        }
    }

    /**
     * 開啟資料庫；檔案毀損時保留它
     *
     * @param flags [SQLiteDatabase] 的開啟旗標
     * @return 資料庫連線，由呼叫端關閉
     * @throws SQLiteException 無法開啟時
     */
    private fun openDatabase(flags: Int): SQLiteDatabase = SQLiteDatabase.openDatabase(databaseFile.path, null, flags) {
        // 不指定毀損的處理方式時，系統會刪除毀損的檔案
    }

    /** 寫入 log 使用的常數 */
    private companion object {

        /** 系統 log 的標籤 */
        const val TAG = "LedgerBackup"
    }
}
