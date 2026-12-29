@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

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
import kotlin.time.Clock

/** 移開帳本並建立空的資料庫；以真實檔案執行，照片目錄和 App 相同，放在資料庫的目錄裡 */
class LedgerMoveAsideTest {

    /** 測試用的暫存帳本 */
    private val ledger = TemporaryLedger()

    /** 要移開的帳本 */
    private val location = ledger.nestedLocation("ledger")

    /** 移開後的目錄；它的上層目錄還不存在 */
    private val targetDirectory = ledger.nestedLocation("moved-aside/20261225T000000Z").databaseDirectory

    /** 被移開的帳本的連線，每次重新啟動都換成新的 */
    private var handle = makeHandle()

    /** 刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    /** 驗證檔頭毀損而打不開時也能移開，檔案與照片的內容都不變，原本的位置是可以讀寫的空資料庫 */
    @Test
    fun moveLedgerAside_檔頭毀損_檔案原樣移開而且新的資料庫可以使用() = runTest {
        // Given
        makeDamagedLedger()
        assertIs<OpenDatabaseResult.Unreadable>(handle.openExisting(location))
        val before = contents(location.databaseDirectory)

        // When
        val result = moveLedgerAside(handle, location, targetDirectory)

        // Then
        assertEquals(MoveLedgerAsideResult.MOVED, result)
        assertEquals(before, contents(targetDirectory))
        assertEquals(emptyList(), orderIds())
        saveOrder("NEW")
        assertEquals(listOf("NEW"), orderIds())
        handle.close()
    }

    /** 驗證記下目標後、改名後或建立後中斷，重新啟動以同一個目標再呼叫一次，結果和一次完成相同 */
    @Test
    fun moveLedgerAside_每一步之後中斷_以同一個目標重做得到相同的結果() = runTest {
        for (completedSteps in 0..2) {
            // Given
            makeDamagedLedger()
            val before = contents(location.databaseDirectory)
            if (completedSteps >= 1) handle.moveDirectory(location, targetDirectory).valueOrFail()
            if (completedSteps >= 2) assertEquals(CreateDatabaseResult.Created, handle.create(location))
            restart()

            // When
            val result = moveLedgerAside(handle, location, targetDirectory)

            // Then
            assertEquals(MoveLedgerAsideResult.MOVED, result, "$completedSteps")
            assertEquals(before, contents(targetDirectory), "$completedSteps")
            assertEquals(1, SystemFileSystem.list(checkNotNull(Path(targetDirectory).parent)).size, "$completedSteps")
            assertEquals(emptyList(), orderIds(), "$completedSteps")
            handle.close()
            ledger.delete()
        }
    }

    /** 驗證移開完成後以同一個目標再呼叫一次，新的資料庫與寫入的訂單留在原本的位置 */
    @Test
    fun moveLedgerAside_已經完成_不移走新的資料庫() = runTest {
        // Given
        makeDamagedLedger()
        moveLedgerAside(handle, location, targetDirectory)
        saveOrder("NEW")
        val before = contents(targetDirectory)

        // When
        val result = moveLedgerAside(handle, location, targetDirectory)

        // Then
        assertEquals(MoveLedgerAsideResult.MOVED, result)
        assertEquals(listOf("NEW"), orderIds())
        assertEquals(before, contents(targetDirectory))
        handle.close()
    }

    /** 驗證沒有資料庫時只建立空的資料庫，不產生移開後的目錄 */
    @Test
    fun moveLedgerAside_還沒有資料庫_建立空的資料庫() = runTest {
        // When
        val result = moveLedgerAside(handle, location, targetDirectory)

        // Then
        assertEquals(MoveLedgerAsideResult.MOVED, result)
        assertEquals(emptyList(), orderIds())
        assertFalse(fileExists(targetDirectory))
        handle.close()
    }

    /** 驗證照片不在資料庫目錄裡，或目標是資料庫目錄本身或它的內容時不移開，已開啟的資料庫照常使用 */
    @Test
    fun moveLedgerAside_照片或目標的位置不能用_不更動資料庫() = runTest {
        // Given
        handle.create(location)
        saveOrder("A1")
        val separated = location.copy(photosDirectory = "${location.databaseDirectory}-photos")
        val attempts = listOf(
            separated to targetDirectory,
            location to location.databaseDirectory,
            location to "${location.databaseDirectory}/",
            location to "${location.databaseDirectory}/moved",
        )

        for ((source, target) in attempts) {
            // When
            val result = moveLedgerAside(handle, source, target)

            // Then
            assertEquals(MoveLedgerAsideResult.DIRECTORY_NOT_MOVED, result, target)
            assertEquals(listOf("A1"), orderIds(), target)
        }
        assertFalse(fileExists(targetDirectory))
        handle.close()
    }

    /** 驗證目標的上層路徑是一般檔案時不移開，帳本的檔案留在原本的位置，換一個目標就能移開 */
    @Test
    fun moveLedgerAside_無法改名_檔案留在原位() = runTest {
        // Given
        makeDamagedLedger()
        val before = contents(location.databaseDirectory)
        val blockedDirectory = ledger.nestedLocation("blocked").databaseDirectory
        writeFile(blockedDirectory, ByteArray(1))

        // When
        val blocked = moveLedgerAside(handle, location, "$blockedDirectory/moved")
        val contentsAfterFailure = contents(location.databaseDirectory)
        val retried = moveLedgerAside(handle, location, targetDirectory)

        // Then
        assertEquals(MoveLedgerAsideResult.DIRECTORY_NOT_MOVED, blocked)
        assertEquals(before, contentsAfterFailure)
        assertEquals(MoveLedgerAsideResult.MOVED, retried)
        assertEquals(before, contents(targetDirectory))
        handle.close()
    }

    /** 驗證改名後無法建立新的資料庫時回傳 `DATABASE_NOT_CREATED`，排除原因後以同一個目標接著完成 */
    @Test
    fun moveLedgerAside_無法建立新的資料庫_排除原因後接著完成() = runTest {
        // Given：資料庫目錄的位置被一般檔案占住
        makeDamagedLedger()
        val before = contents(location.databaseDirectory)
        handle.moveDirectory(location, targetDirectory).valueOrFail()
        writeFile(location.databaseDirectory, ByteArray(1))

        // When
        val blocked = moveLedgerAside(handle, location, targetDirectory)
        SystemFileSystem.delete(Path(location.databaseDirectory))
        val resumed = moveLedgerAside(handle, location, targetDirectory)

        // Then
        assertEquals(MoveLedgerAsideResult.DATABASE_NOT_CREATED, blocked)
        assertEquals(MoveLedgerAsideResult.MOVED, resumed)
        assertEquals(before, contents(targetDirectory))
        assertEquals(emptyList(), orderIds())
        handle.close()
    }

    /** 建立有一筆訂單與一張照片的帳本，關閉後覆寫資料庫的檔頭 */
    private suspend fun makeDamagedLedger() {
        assertEquals(CreateDatabaseResult.Created, handle.create(location))
        saveOrder("OLD")
        handle.close()
        writeFile("${location.photosDirectory}/photo.jpg", byteArrayOf(1, 2, 3))
        val content = readFile(location.databasePath)
        content.fill(element = 0x5A, fromIndex = 0, toIndex = 100)
        writeFile(location.databasePath, content)
    }

    /** 關閉連線並換成新的一個，和重新啟動 App 之後相同 */
    private suspend fun restart() {
        handle.close()
        handle = makeHandle()
    }

    /**
     * 建立還沒開啟的連線
     *
     * @return 以真實檔案執行的新 [DatabaseHandle]
     */
    private fun makeHandle() = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /**
     * 寫入一筆訂單，寫入失敗時測試失敗
     *
     * @param id 訂單編號
     */
    private suspend fun saveOrder(id: String) {
        handle.write { OrderRecords(it).insert(makeOrder(id)) }.valueOrFail()
    }

    /**
     * 讀取目前開啟的資料庫的全部訂單編號，讀取失敗時測試失敗
     *
     * @return 全部訂單編號
     */
    private suspend fun orderIds(): List<String> =
        handle.read { database -> OrderRecords(database).fetchAll().map { it.id } }.valueOrFail()

    /**
     * 讀出目錄底下每個檔案的內容
     *
     * @param directory 要讀的目錄
     * @return 檔案路徑中 [directory] 之後的部分對應內容；空目錄不列入
     */
    private fun contents(directory: String): Map<String, List<Byte>> = SystemFileSystem
        .list(Path(directory))
        .flatMap { entry ->
            val isDirectory = SystemFileSystem.metadataOrNull(entry)?.isDirectory == true
            if (isDirectory) {
                contents(entry.toString()).map { (name, content) -> "${entry.name}/$name" to content }
            } else {
                listOf(entry.name to readFile(entry.toString()).toList())
            }
        }.toMap()
}
