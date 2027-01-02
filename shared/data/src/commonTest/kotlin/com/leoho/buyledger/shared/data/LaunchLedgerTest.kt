@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertTrue
import kotlin.time.Clock

/** 啟動準備使用的帳本入口；以真實檔案執行，照片目錄和 App 相同，放在資料庫的目錄裡 */
class LaunchLedgerTest {

    /** 測試用的暫存帳本 */
    private val files = TemporaryLedger()

    /** 帳本的位置 */
    private val location = files.nestedLocation("ledger")

    /** 放被移開的帳本的目錄 */
    private val movedAsideDirectory = files.nestedLocation("LedgerMovedAside").databaseDirectory

    /** 共用資料庫的連線 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 以 [handle] 建立的入口 */
    private val ledger = makeLaunchLedger(handle, location)

    /** 刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() {
        files.delete()
    }

    /** 驗證沒有帳本時回報沒有帳本，不建立任何檔案；建立之後再開啟就可以使用 */
    @Test
    fun openAndCheck_沒有帳本_建立之後可以使用() = runTest {
        // When
        val missing = ledger.openAndCheck()
        val existsAfterOpening = fileExists(location.databaseDirectory)
        val created = ledger.create()
        handle.close()
        val reopened = ledger.openAndCheck()

        // Then
        assertEquals(LaunchLedgerResult.Missing, missing)
        assertFalse(existsAfterOpening)
        assertEquals(LaunchLedgerResult.Usable, created)
        assertEquals(LaunchLedgerResult.Usable, reopened)
        assertTrue(ledger.hasDatabaseFile())
        handle.close()
    }

    /** 驗證檔頭毀損時回報毀損與例外的型別，檔案內容不變 */
    @Test
    fun openAndCheck_檔頭毀損_回報毀損而且檔案不變() = runTest {
        // Given
        createClosedLedger()
        val content = readFile(location.databasePath).also { it.fill(element = 0x5A, fromIndex = 0, toIndex = 100) }
        writeFile(location.databasePath, content)

        // When
        val result = ledger.openAndCheck()

        // Then
        val failed = assertIs<LaunchLedgerResult.Failed>(result)
        assertEquals(LaunchFailureReason.DAMAGED, failed.reason)
        assertNotNull(failed.errorType)
        assertEquals(content.toList(), readFile(location.databasePath).toList())
    }

    // spectra-scenario: android-app / The database file lost its content but photos remain
    /** 驗證資料庫不見但照片還在時當成毀損，不建立新的帳本 */
    @Test
    fun openAndCheck_只剩照片_回報毀損而且不建立檔案() = runTest {
        // Given
        writeFile("${location.photosDirectory}/photo", byteArrayOf(1))

        // When
        val result = ledger.openAndCheck()

        // Then
        assertEquals(LaunchLedgerResult.Failed(LaunchFailureReason.DAMAGED, errorType = null), result)
        assertFalse(ledger.hasDatabaseFile())
    }

    /** 驗證版本較新時回報原因 */
    @Test
    fun openAndCheck_版本較新_回報需要較新的App() = runTest {
        // Given
        createClosedLedger()
        val driver = fileDriverFactory().open(location)
        driver.execute(null, "PRAGMA user_version = 99", 0)
        driver.close()

        // When
        val result = ledger.openAndCheck()

        // Then
        assertEquals(LaunchLedgerResult.Failed(LaunchFailureReason.NEWER_SCHEMA, errorType = null), result)
    }

    /** 驗證資料庫的位置是目錄而打不開時不當成毀損 */
    @Test
    fun openAndCheck_系統打不開_不當成毀損() = runTest {
        // Given：目錄不是空的檔案，所以會嘗試開啟
        SystemFileSystem.createDirectories(Path(location.databasePath, "content"))

        // When
        val result = ledger.openAndCheck()

        // Then
        assertEquals(LaunchFailureReason.UNREADABLE, assertIs<LaunchLedgerResult.Failed>(result).reason)
    }

    // spectra-scenario: android-app / Launching with a damaged page
    /** 驗證沒有檢查完與檢查出毀損分開回報 */
    @Test
    fun openAndCheck_檢查失敗_區分毀損與沒有檢查完() = runTest {
        for ((isDamaged, reason) in listOf(
            true to LaunchFailureReason.DAMAGED,
            false to LaunchFailureReason.UNREADABLE,
        )) {
            // Given
            val handle = DatabaseHandle(FailingCheckDriverFactory(isDamaged), Clock.System, Dispatchers.Default)
            handle.create(location)

            // When
            val result = makeLaunchLedger(handle, location).openAndCheck()

            // Then
            assertEquals(LaunchLedgerResult.Failed(reason, errorType = null), result)
            handle.close()
        }
    }

    /** 驗證資料庫目錄建立不出來時回報沒有建立 */
    @Test
    fun create_目錄無法建立_回報沒有建立() = runTest {
        // Given
        writeFile(location.databaseDirectory, ByteArray(1))

        // When
        val result = ledger.create()

        // Then
        assertEquals(LaunchFailureReason.NOT_CREATED, assertIs<LaunchLedgerResult.Failed>(result).reason)
    }

    /** 驗證分得出沒有訂單、照片都在、照片檔不見與讀不到 */
    @Test
    fun checkContents_各種內容_分別回報() = runTest {
        // Given
        ledger.create()
        val empty = ledger.checkContents()
        val photo = "${location.photoStagingDirectory}/1"
        writeFile(photo, byteArrayOf(1, 2, 3))
        makeOrderRepository(handle)
            .createOrder(OrderInput(makeOrder("A1"), listOf(PhotoInput.Staged(photo))))
            .valueOrFail()

        // When
        val complete = ledger.checkContents()
        SystemFileSystem.list(Path(location.photosDirectory)).filter { it.name != ".staging" }.forEach {
            SystemFileSystem.delete(it)
        }
        val incomplete = ledger.checkContents()
        handle.close()
        val closed = ledger.checkContents()

        // Then
        assertEquals(LaunchLedgerContents.NO_ORDERS, empty)
        assertEquals(LaunchLedgerContents.COMPLETE, complete)
        assertEquals(LaunchLedgerContents.PHOTOS_MISSING, incomplete)
        assertEquals(LaunchLedgerContents.UNKNOWN, closed)
    }

    // spectra-scenario: android-app / Starting again when no ledger directory exists
    /** 驗證沒有帳本目錄時直接建立空的帳本，不留下移開用的目錄 */
    @Test
    fun moveAside_沒有帳本目錄_只建立空的帳本() = runTest {
        // When
        val result = ledger.moveAside("$movedAsideDirectory/20270102T000000000Z")

        // Then
        assertEquals(MoveLedgerAsideResult.MOVED, result)
        assertEquals(LaunchLedgerContents.NO_ORDERS, ledger.checkContents())
        assertFalse(fileExists(movedAsideDirectory))
        handle.close()
    }

    /** 驗證移開之後原本的訂單留在移開的目錄，開啟的是空的帳本 */
    @Test
    fun moveAside_有帳本_移開後是空的帳本() = runTest {
        // Given
        createClosedLedger()
        val target = "$movedAsideDirectory/20270102T000000000Z"

        // When
        val result = ledger.moveAside(target)

        // Then
        assertEquals(MoveLedgerAsideResult.MOVED, result)
        assertEquals(LaunchLedgerContents.NO_ORDERS, ledger.checkContents())
        assertEquals(LaunchLedgerResult.Usable, ledger.openAndCheck())
        assertTrue(fileExists("$target/BuyLedger-shared.db"))
        handle.close()
    }

    /** 建立有一筆訂單的帳本，再關閉連線 */
    private suspend fun createClosedLedger() {
        assertEquals(CreateDatabaseResult.Created, handle.create(location))
        handle.write { OrderRecords(it).insert(makeOrder("OLD")) }.valueOrFail()
        handle.close()
    }
}
