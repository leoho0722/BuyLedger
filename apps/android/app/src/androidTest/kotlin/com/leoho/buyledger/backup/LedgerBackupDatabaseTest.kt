package com.leoho.buyledger.backup

import android.content.Context
import android.database.DatabaseUtils
import android.database.sqlite.SQLiteDatabase
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.platform.LedgerPaths
import java.io.File
import java.io.RandomAccessFile
import java.security.MessageDigest
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試備份之前對資料庫檔案的檢查與整理，使用系統的 SQLite */
class LedgerBackupDatabaseTest {

    /** 受測 App 的 context */
    private val context: Context = InstrumentationRegistry.getInstrumentation().targetContext

    /** 這個測試自己的目錄，和 App 的帳本分開 */
    private val directory = File(context.cacheDir, "LedgerBackupDatabaseTest")

    /** 帳本的位置 */
    private val paths = LedgerPaths(directory)

    /** 受測的資料庫檔案 */
    private val databaseFile = paths.databaseFile

    /** 受測的一次備份 */
    private val operation = LedgerBackupOperation(paths, openedRecord = File(directory, "ledger-opened"))

    /** 清掉上一次中斷時留下的檔案 */
    @BeforeTest
    fun setUp() {
        directory.deleteRecursively()
        checkNotNull(databaseFile.parentFile).mkdirs()
    }

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    // spectra-scenario: android-backup-and-transfer / Backing up a corrupted database
    /** 驗證檔頭毀損時中止備份，沒有交出檔案，資料庫檔案不變 */
    @Test
    fun backUp_檔頭毀損_中止備份而且檔案不變() {
        // Given
        createDatabase(databaseFile)
        damageDatabase { it.write(ByteArray(HEADER_SIZE) { DAMAGE }) }

        // When / Then
        assertAbortsWithoutChangingDatabase()
    }

    // spectra-scenario: android-backup-and-transfer / Backing up a database with a damaged page
    /** 驗證檔頭正常但其中一頁毀損時中止備份，沒有交出檔案，資料庫檔案不變 */
    @Test
    fun backUp_其中一頁毀損_中止備份而且檔案不變() {
        // Given
        createDatabase(databaseFile)
        damageLastPage()

        // When / Then
        assertAbortsWithoutChangingDatabase()
    }

    /** 驗證檔案被截斷時中止備份，沒有交出檔案，資料庫檔案不變 */
    @Test
    fun backUp_檔案被截斷_中止備份而且檔案不變() {
        // Given
        createDatabase(databaseFile)
        damageDatabase { it.setLength(it.length() / 2) }

        // When / Then
        assertAbortsWithoutChangingDatabase()
    }

    // spectra-scenario: android-backup-and-transfer / Backing up a database without content
    /** 驗證檔案是 0 位元組，或只有檔頭而沒有帳本時中止備份，沒有交出檔案，資料庫檔案不變 */
    @Test
    fun backUp_資料庫沒有內容_中止備份而且檔案不變() {
        val makers = listOf<() -> Unit>(
            { databaseFile.writeBytes(ByteArray(0)) },
            { openDatabase(databaseFile).close() },
        )
        for (makeDatabaseWithoutContent in makers) {
            // Given
            setUp()
            makeDatabaseWithoutContent()

            // When / Then
            assertAbortsWithoutChangingDatabase()
        }
    }

    /** 驗證毀損時最近的寫入還在 WAL，檢查之後也沒有併入毀損的檔案 */
    @Test
    fun backUp_毀損而且WAL還有內容_WAL沒有併入資料庫檔案() {
        // Given
        createDatabaseWithRecentWriteInWal()
        damageLastPage()

        // When / Then
        assertAbortsWithoutChangingDatabase()
        assertTrue(walFile().length() > 0, "WAL 的內容不見了")
    }

    // spectra-scenario: android-backup-and-transfer / Backing up after recent writes
    /** 驗證交出檔案時 WAL 已經清空，只還原資料庫檔案也讀得到最近的寫入 */
    @Test
    fun backUp_最近的寫入還在WAL_交出檔案時已經併入() {
        // Given
        createDatabaseWithRecentWriteInWal()
        val backedUpFile = File(directory, "backed-up.db")
        var walLength = walFile().length()
        assertTrue(walLength > 0, "WAL 一開始就是空的")

        // When
        operation.backUp {
            walLength = walFile().length()
            databaseFile.copyTo(backedUpFile)
        }

        // Then
        val recentCount = openDatabase(backedUpFile).use {
            DatabaseUtils.longForQuery(it, "SELECT count(*) FROM recent", null)
        }
        assertEquals(0L, walLength)
        assertEquals(1L, recentCount)
    }

    /** 驗證其他連線正在寫入而無法清空 WAL 時照常備份 */
    @Test
    fun backUp_其他連線正在寫入_照常備份() {
        // Given
        createDatabaseWithRecentWriteInWal()
        var walLength: Long? = null

        // When
        openDatabase(databaseFile).use { writer ->
            writer.beginTransactionNonExclusive()
            try {
                operation.backUp { walLength = walFile().length() }
            } finally {
                writer.endTransaction()
            }
        }

        // Then
        assertTrue(checkNotNull(walLength) { "沒有交出檔案" } > 0, "WAL 已經清空，沒有測到寫入中的情形")
    }

    // spectra-scenario: android-backup-and-transfer / Backing up before the first launch
    /** 驗證還沒有資料庫檔案時照常備份，也不建立資料庫檔案 */
    @Test
    fun backUp_沒有資料庫檔案_照常備份而且不建立() {
        // Given
        var isHandedOver = false

        // When
        operation.backUp { isHandedOver = true }

        // Then
        assertTrue(isHandedOver)
        assertFalse(databaseFile.exists())
    }

    /** 計算大小與交出檔案兩次呼叫都要丟出例外，沒有交出檔案，而且資料庫檔案的 SHA-256 不變 */
    private fun assertAbortsWithoutChangingDatabase() {
        val before = sha256(databaseFile)
        var isHandedOver = false

        repeat(2) {
            assertFailsWith<LedgerBackupAbortedException> {
                operation.backUp { isHandedOver = true }
            }
        }

        assertFalse(isHandedOver, "毀損時仍然交出檔案")
        assertContentEquals(before, sha256(databaseFile), "資料庫檔案改變了")
    }

    /** 建立資料庫，最後一筆寫入只在 `-wal`，和 App 沒有正常關閉連線時相同 */
    private fun createDatabaseWithRecentWriteInWal() {
        val source = File(directory, "source.db")
        createDatabase(source)
        // 連線還開著時複製；關閉之後 WAL 就會併入
        openDatabase(source).use { database ->
            database.execSQL("INSERT INTO recent (content) VALUES ('recent')")
            source.copyTo(databaseFile)
            File("${source.path}-wal").copyTo(walFile())
        }
    }

    /**
     * 建立有 schema 版本與很多頁的資料庫並關閉；檔案的最後一頁屬於 `filler`
     *
     * @param file 要建立的檔案
     */
    private fun createDatabase(file: File) {
        openDatabase(file).use { database ->
            database.execSQL("CREATE TABLE recent (id INTEGER PRIMARY KEY, content TEXT NOT NULL)")
            database.execSQL("CREATE TABLE filler (id INTEGER PRIMARY KEY, content TEXT NOT NULL)")
            repeat(FILLER_COUNT) {
                database.execSQL("INSERT INTO filler (content) VALUES (?)", arrayOf("x".repeat(FILLER_LENGTH)))
            }
            database.version = 1
        }
    }

    /**
     * 以 WAL 模式開啟，不存在時建立
     *
     * @param file 資料庫檔案
     * @return 資料庫連線，由呼叫端關閉
     */
    private fun openDatabase(file: File): SQLiteDatabase = SQLiteDatabase.openDatabase(
        file.path,
        null,
        SQLiteDatabase.CREATE_IF_NECESSARY or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING,
    )

    /** 覆寫資料庫檔案的最後一頁 */
    private fun damageLastPage() = damageDatabase { file ->
        file.seek(PAGE_SIZE_OFFSET)
        // 檔頭以 1 代表 65536
        val pageSize = file.readUnsignedShort().let { if (it == 1) 65_536 else it }
        file.seek(file.length() - pageSize)
        file.write(ByteArray(pageSize) { DAMAGE })
    }

    /**
     * 直接修改資料庫檔案的內容
     *
     * @param damage 修改檔案；一開始的位置在檔案開頭
     */
    private fun damageDatabase(damage: (RandomAccessFile) -> Unit) {
        RandomAccessFile(databaseFile, "rw").use(damage)
    }

    /**
     * 受測資料庫的 WAL
     *
     * @return `-wal` 檔案，可以不存在
     */
    private fun walFile(): File = File("${databaseFile.path}-wal")

    /**
     * 計算檔案的 SHA-256
     *
     * @param file 要計算的檔案
     * @return SHA-256 的位元組
     */
    private fun sha256(file: File): ByteArray = MessageDigest.getInstance("SHA-256").digest(file.readBytes())

    /** 測試共用的常數 */
    private companion object {

        /** SQLite 檔頭的位元組數 */
        const val HEADER_SIZE = 100

        /** 檔頭記錄每頁大小的位置，兩個位元組、高位在前 */
        const val PAGE_SIZE_OFFSET = 16L

        /** 覆寫毀損範圍的位元組，不是有效的檔頭或頁面種類 */
        const val DAMAGE: Byte = 0x5A

        /** `filler` 的資料列數，足以占用很多頁 */
        const val FILLER_COUNT = 200

        /** `filler` 每一列的字數 */
        const val FILLER_LENGTH = 1_000
    }
}
