package com.leoho.buyledger.testing

import android.database.DatabaseUtils
import android.database.sqlite.SQLiteDatabase
import java.io.File
import java.io.RandomAccessFile
import java.security.MessageDigest

/** SQLite 檔頭的位元組數 */
private const val HEADER_SIZE = 100

/** 檔頭記錄每頁大小的位置，兩個位元組、高位在前 */
private const val PAGE_SIZE_OFFSET = 16L

/** 覆寫毀損範圍的位元組，不是有效的檔頭或頁面種類 */
private const val DAMAGE: Byte = 0x5A

/**
 * 計算檔案的 SHA-256
 *
 * @receiver 要計算的檔案
 * @return 十六進位的字串
 */
fun File.sha256(): String = MessageDigest.getInstance("SHA-256").digest(readBytes()).toHexString()

/**
 * 找出目錄中含有一段文字的檔案，包含子目錄
 *
 * @receiver 要搜尋的目錄
 * @param text 要找的文字，只有 ASCII 字元
 * @return 含有 [text] 的檔案名稱
 */
fun File.namesOfFilesContaining(text: String): List<String> {
    check(isDirectory) { "找不到要搜尋的目錄" }
    return walk()
        .filter { it.isFile && it.canRead() && text in it.readText(Charsets.ISO_8859_1) }
        .map { it.name }
        .toList()
}

/**
 * 覆寫資料庫的檔頭，之後打不開
 *
 * @receiver 沒有連線的資料庫檔案
 */
fun File.overwriteDatabaseHeader() {
    RandomAccessFile(this, "rw").use { it.write(ByteArray(HEADER_SIZE) { DAMAGE }) }
}

/**
 * 只留下前半部的內容
 *
 * @receiver 沒有連線的資料庫檔案
 */
fun File.truncateDatabase() {
    RandomAccessFile(this, "rw").use { it.setLength(it.length() / 2) }
}

/**
 * 把帳本改回第 1 版：加上第 1 版才有的兩張表，其他內容不變
 *
 * @receiver 沒有連線的資料庫檔案
 */
fun File.convertToFirstVersion() {
    // 和 App 相同的模式，關閉時才不會改變日誌模式
    val flags = SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING
    SQLiteDatabase.openDatabase(path, null, flags).use {
        it.execSQL("CREATE TABLE MigrationMeta (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)")
        it.execSQL(
            """
            CREATE TABLE MigrationIssue (
                id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                createdAt INTEGER NOT NULL,
                code TEXT NOT NULL,
                entity TEXT NOT NULL,
                reference TEXT NOT NULL,
                detail TEXT NOT NULL
            )
            """,
        )
        it.version = 1
    }
}

/**
 * 讀出帳本記錄的版本
 *
 * @receiver 沒有連線的資料庫檔案
 * @return schema 的版本
 */
fun File.readLedgerVersion(): Int =
    SQLiteDatabase.openDatabase(path, null, SQLiteDatabase.OPEN_READONLY).use { it.version }

/**
 * 覆寫一個資料表的第一頁，檔頭不變；讀到這個資料表或做完整性檢查時才會發現
 *
 * @receiver 沒有連線的資料庫檔案
 * @param table 開啟資料庫時不會讀取的資料表
 */
fun File.damageDatabasePage(table: String) {
    // 和 App 相同的模式，關閉時才不會改變日誌模式
    val flags = SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING
    val pageNumber = SQLiteDatabase.openDatabase(path, null, flags).use {
        DatabaseUtils.longForQuery(it, "SELECT rootpage FROM sqlite_master WHERE name = ?", arrayOf(table))
    }
    RandomAccessFile(this, "rw").use { file ->
        file.seek(PAGE_SIZE_OFFSET)
        // 檔頭以 1 代表 65536
        val pageSize = file.readUnsignedShort().let { if (it == 1) 65_536 else it }
        file.seek((pageNumber - 1) * pageSize)
        file.write(ByteArray(pageSize) { DAMAGE })
    }
}
