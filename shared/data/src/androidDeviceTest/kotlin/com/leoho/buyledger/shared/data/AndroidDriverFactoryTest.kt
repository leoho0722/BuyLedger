@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import android.database.sqlite.SQLiteDatabase
import app.cash.sqldelight.db.SqlDriver
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.util.Locale
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Clock

/** 正式驅動的連線設定，只能在裝置上讀回 */
class AndroidDriverFactoryTest {

    /** 測試用的暫存帳本，資料庫與照片都放在它的目錄裡 */
    private val ledger = TemporaryLedger()

    /** [createDatabaseWithRecentWriteInWal] 複製檔案的來源 */
    private val walSource = ledger.location("source")

    /** 測試之前的語言 */
    private val originalLocale = Locale.getDefault()

    /** 恢復語言並刪除暫存帳本的目錄 */
    @AfterTest
    fun tearDown() {
        Locale.setDefault(originalLocale)
        ledger.delete()
    }

    /** 驗證交易內與交易外的查詢都使用 WAL，同步模式都是 `FULL` (值是 2)；兩者可能使用不同的連線 */
    @Test
    fun open_交易內與交易外_日誌模式與同步模式相同() = runTest {
        // Given
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
        assertEquals(CreateDatabaseResult.Created, handle.create(ledger.location))
        handle.close()

        // When
        val driver = fileDriverFactory().open(ledger.location)
        val outsideTransaction = driver.settings()
        val insideTransaction = LedgerDatabase(driver).transactionWithResult { driver.settings() }
        driver.close()

        // Then
        val expected = mapOf("journal_mode" to "wal", "synchronous" to "2", "foreign_keys" to "1")
        assertEquals(expected, outsideTransaction)
        assertEquals(expected, insideTransaction)
    }

    /** 驗證開啟並讀取帳本不改寫檔案；上次有正常關閉，沒有留下還沒併入的 WAL */
    @Test
    fun open_只有讀取_檔案內容不變() = runTest {
        // Given
        val databaseFile = createClosedDatabase()
        val original = databaseFile.readBytes()

        // When
        val driver = fileDriverFactory().open(ledger.location)
        driver.text("PRAGMA quick_check")
        driver.close()

        // Then
        assertContentEquals(original, databaseFile.readBytes())
    }

    // spectra-scenario: android-app / The device language changed before a ledger that cannot be used is opened / damaged page
    /** 驗證語言改變之後開啟內容毀損的帳本，系統不會把新的語言寫進檔案 */
    @Test
    fun openExisting_語言改變而且內容毀損_回報毀損而且檔案內容不變() = runTest {
        // Given
        Locale.setDefault(Locale.JAPAN)
        val databaseFile = createClosedDatabase()
        damageLastTable(databaseFile)
        val damaged = databaseFile.readBytes()
        Locale.setDefault(Locale.TAIWAN)

        // When
        val result = openExisting()

        // Then
        assertEquals(UnreadableReason.DAMAGED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
        assertContentEquals(damaged, databaseFile.readBytes())
    }

    // spectra-scenario: android-app / The device language changed before a ledger that cannot be used is opened / newer version
    /** 驗證語言改變之後開啟較新版本的帳本，系統不會把新的語言寫進檔案 */
    @Test
    fun openExisting_語言改變而且版本較新_檔案內容不變() = runTest {
        // Given
        Locale.setDefault(Locale.JAPAN)
        val databaseFile = createClosedDatabase()
        val newerVersion = LedgerDatabase.Schema.version + 1
        val driver = fileDriverFactory().open(ledger.location)
        driver.execute(identifier = null, sql = "PRAGMA user_version = $newerVersion", parameters = 0)
        driver.close()
        val original = databaseFile.readBytes()
        Locale.setDefault(Locale.TAIWAN)

        // When
        val result = openExisting()

        // Then
        assertEquals(OpenDatabaseResult.NewerSchema(newerVersion), result)
        assertContentEquals(original, databaseFile.readBytes())
    }

    /** 驗證最近的寫入還在 WAL 而且內容毀損時，資料庫檔案與 WAL 的內容都不變 */
    @Test
    fun openExisting_內容毀損而且WAL還有內容_資料庫檔案與WAL都不變() = runTest {
        // Given
        val files = createDatabaseWithRecentWriteInWal("PRAGMA application_id = 1")
        damageLastTable(files.first(), intactLocation = walSource)
        val original = files.map(File::readBytes)

        // When
        val result = openExisting()

        // Then
        assertEquals(UnreadableReason.DAMAGED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
        assertUnchanged(original, files)
    }

    /** 驗證較新的版本還在 WAL 時讀得到版本，而且資料庫檔案與 WAL 的內容都不變 */
    @Test
    fun openExisting_版本較新而且WAL還有內容_資料庫檔案與WAL都不變() = runTest {
        // Given
        val newerVersion = LedgerDatabase.Schema.version + 1
        val files = createDatabaseWithRecentWriteInWal("PRAGMA user_version = $newerVersion")
        val original = files.map(File::readBytes)

        // When
        val result = openExisting()

        // Then
        assertEquals(OpenDatabaseResult.NewerSchema(newerVersion), result)
        assertUnchanged(original, files)
    }

    /** 驗證第一次建立時在寫入檔頭的途中中斷，視為還沒有建立，之後仍可以建立 */
    @Test
    fun openExisting_寫入檔頭的途中中斷_回傳missing而且之後可以建立() = runTest {
        // Given
        interruptHeaderWrite()
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

        // When
        val openResult = handle.openExisting(ledger.location)
        val createResult = handle.create(ledger.location)
        handle.close()

        // Then
        assertEquals(OpenDatabaseResult.Missing, openResult)
        assertEquals(CreateDatabaseResult.Created, createResult)
    }

    /** 驗證語言改變之後，正常的帳本照樣開啟，而且通過檢查 */
    @Test
    fun openExisting_語言改變_正常開啟() = runTest {
        // Given
        Locale.setDefault(Locale.JAPAN)
        createClosedDatabase()
        Locale.setDefault(Locale.TAIWAN)
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

        // When
        val openResult = handle.openExisting(ledger.location)
        val checkResult = handle.checkIntegrity()
        handle.close()

        // Then
        assertEquals(OpenDatabaseResult.Opened, openResult)
        assertEquals(IntegrityCheckResult.PASSED, checkResult)
    }

    /**
     * 以新的物件開啟既有的帳本再關閉
     *
     * @return 開啟的結果
     */
    private suspend fun openExisting(): OpenDatabaseResult {
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
        return handle.openExisting(ledger.location).also { handle.close() }
    }

    /**
     * 建立空的帳本並正常關閉
     *
     * @param location 資料庫與照片的位置
     * @return 沒有連線的資料庫檔案
     */
    private suspend fun createClosedDatabase(location: LedgerStorageLocation = ledger.location): File {
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
        assertEquals(CreateDatabaseResult.Created, handle.create(location))
        handle.close()
        return File(location.databasePath)
    }

    /**
     * 建立最近的寫入還在 `-wal` 的帳本，和 App 沒有關閉連線就結束時相同
     *
     * @param sql 最近的寫入
     * @return 資料庫檔案與它的 `-wal`
     */
    private suspend fun createDatabaseWithRecentWriteInWal(sql: String): List<File> {
        createClosedDatabase(walSource)
        val driver = fileDriverFactory().open(walSource)
        driver.execute(identifier = null, sql = sql, parameters = 0)
        // 連線還開著時複製；關閉之後 WAL 就會併入
        val files = listOf("", "-wal").map { suffix ->
            File(walSource.databasePath + suffix).copyTo(File(ledger.location.databasePath + suffix))
        }
        driver.close()
        assertTrue(files.last().length() > 0, "WAL 一開始就是空的")
        return files
    }

    /** 留下第一次建立時，檔頭已經寫入、但還沒有提交就中斷的檔案 */
    private fun interruptHeaderWrite() {
        val databaseFile = File(ledger.location.databasePath)
        checkNotNull(databaseFile.parentFile).mkdirs()
        val flags = SQLiteDatabase.CREATE_IF_NECESSARY or
            SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING or
            SQLiteDatabase.NO_LOCALIZED_COLLATORS
        SQLiteDatabase.openDatabase(databaseFile.path, null, flags).close()
        assertTrue(databaseFile.length() > 0, "沒有寫入檔頭")
        // 日誌的檔頭依序是識別碼、頁數、檢查碼的起點、原本的頁數與磁區大小；原本是 0 頁，復原時會清空檔案
        val journal = ByteBuffer
            .allocate(JOURNAL_SECTOR_SIZE)
            .put(journalMagic)
            .putInt(0)
            .putInt(0)
            .putInt(0)
            .putInt(JOURNAL_SECTOR_SIZE)
        File("${databaseFile.path}-journal").writeBytes(journal.array())
    }

    /**
     * 確認每個檔案的內容都不變
     *
     * @param original 開啟之前的內容，順序和 [files] 相同
     * @param files 要檢查的檔案
     */
    private fun assertUnchanged(original: List<ByteArray>, files: List<File>) {
        files.zip(original).forEach { (file, content) ->
            assertContentEquals(content, file.readBytes(), "${file.name} 改變了")
        }
    }

    /**
     * 覆寫一個資料表的第一頁；檔頭與資料表的清單正常，開啟時不會發現
     *
     * @param databaseFile 沒有連線的資料庫檔案
     * @param intactLocation 頁面配置和 [databaseFile] 相同的帳本，開啟它來找出位置；預設是同一份
     */
    private fun damageLastTable(databaseFile: File, intactLocation: LedgerStorageLocation = ledger.location) {
        val driver = fileDriverFactory().open(intactLocation)
        val pageSize = checkNotNull(driver.text("PRAGMA page_size")).toInt()
        val pageNumber =
            checkNotNull(driver.text("SELECT max(rootpage) FROM sqlite_master WHERE type = 'table'")).toLong()
        driver.close()
        RandomAccessFile(databaseFile, "rw").use { file ->
            file.seek((pageNumber - 1) * pageSize)
            file.write(ByteArray(pageSize) { DAMAGE })
        }
    }

    /**
     * 以這個連線讀取影響資料安全的設定
     *
     * @return 設定的名稱與目前的值
     */
    private fun SqlDriver.settings(): Map<String, String?> =
        listOf("journal_mode", "synchronous", "foreign_keys").associateWith { text("PRAGMA $it") }

    /** 直接寫入檔案的內容 */
    private companion object {

        /** 毀損時覆寫的內容 */
        const val DAMAGE: Byte = 0x7F

        /** `-journal` 的檔頭占用的位元組數 */
        const val JOURNAL_SECTOR_SIZE = 4_096

        /** `-journal` 開頭的識別碼 */
        val journalMagic = "d9d505f920a163d7".hexToByteArray()
    }
}
