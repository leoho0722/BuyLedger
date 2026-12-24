@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/** 以真實檔案執行 */
class DatabaseHandleTest {

    private val ledger = TemporaryLedger()
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // spectra-scenario: shared-ledger-database / Opening a missing database
    @Test
    fun openExisting_檔案不存在_回傳missing且不建立任何檔案() = runTest {
        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.Missing, result)
        assertFalse(fileExists(ledger.location.databaseDirectory))
    }

    // spectra-scenario: shared-ledger-database / Creation was interrupted
    @Test
    fun openExisting_檔案是0位元組_回傳missing且之後可以建立() = runTest {
        // Given
        writeFile(ledger.location.databasePath, ByteArray(0))

        // When
        val firstResult = handle.openExisting(ledger.location)
        val secondResult = handle.openExisting(ledger.location)
        val createResult = handle.create(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.Missing, firstResult)
        assertEquals(OpenDatabaseResult.Missing, secondResult, "第一次開啟建立了資料表")
        assertEquals(CreateDatabaseResult.Created, createResult)
        assertEquals(emptyList(), orderIds())
        handle.close()
    }

    @Test
    fun moveDirectory_資料庫已開啟_關閉後整個目錄改名() = runTest {
        // Given
        val target = ledger.location("moved")
        handle.create(ledger.location)
        saveOrders(listOf("A1"))
        writeFile("${ledger.location.databaseDirectory}/OrderPhotos/photo", byteArrayOf(1))

        // When
        handle.moveDirectory(ledger.location, target.databaseDirectory).valueOrFail()

        // Then
        assertEquals(PersistenceFailure.DatabaseUnavailable, handle.read { }.failureOrFail())
        assertFalse(fileExists(ledger.location.databaseDirectory))
        assertTrue(fileExists("${target.databaseDirectory}/OrderPhotos/photo"))
        assertEquals(OpenDatabaseResult.Opened, handle.openExisting(target))
        assertEquals(listOf("A1"), orderIds())
        handle.close()
    }

    @Test
    fun moveDirectory_目標已存在或來源不存在_不更動檔案() = runTest {
        // Given
        val target = ledger.location("moved")
        handle.create(ledger.location)
        saveOrders(listOf("A1"))
        writeFile("${target.databaseDirectory}/file", byteArrayOf(1))

        // When
        val existing = handle.moveDirectory(ledger.location, target.databaseDirectory)
        val missing = handle.moveDirectory(ledger.location("missing"), ledger.location("other").databaseDirectory)

        // Then
        assertIs<PersistenceResult.Success<Unit>>(existing)
        assertIs<PersistenceResult.Success<Unit>>(missing)
        assertTrue(fileExists("${target.databaseDirectory}/file"))
        assertFalse(fileExists(ledger.location("other").databaseDirectory))
        assertEquals(OpenDatabaseResult.Opened, handle.openExisting(ledger.location))
        assertEquals(listOf("A1"), orderIds())
        handle.close()
    }

    @Test
    fun moveDirectory_無法改名_回傳失敗() = runTest {
        // Given
        handle.create(ledger.location)

        // When
        val result = handle.moveDirectory(ledger.location, ledger.location("missing/child").databaseDirectory)

        // Then
        assertIs<PersistenceFailure.SaveFailed>(result.failureOrFail())
        assertTrue(fileExists(ledger.location.databasePath))
    }

    // spectra-scenario: shared-ledger-database / Opening a truncated file
    @Test
    fun openExisting_檔案被截斷_回傳unreadable() = runTest {
        // Given
        handle.create(ledger.location)
        saveOrders((1..500).map { "A$it" })
        handle.close()
        val content = readFile(ledger.location.databasePath)
        writeFile(ledger.location.databasePath, content.copyOf(content.size / 2))

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertIs<OpenDatabaseResult.Unreadable>(result)
        assertEquals(PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable), readOrderIds())
    }

    @Test
    fun openExisting_檔案不是資料庫_回傳unreadable且不更動檔案() = runTest {
        // Given
        val content = "這不是資料庫，只是一段夠長的文字，長度超過 SQLite 的檔頭 100 個位元組".encodeToByteArray()
        writeFile(ledger.location.databasePath, content)

        // When
        val openResult = handle.openExisting(ledger.location)
        val createResult = handle.create(ledger.location)

        // Then
        assertIs<OpenDatabaseResult.Unreadable>(openResult)
        assertEquals(CreateDatabaseResult.AlreadyExists, createResult)
        assertTrue(content.contentEquals(readFile(ledger.location.databasePath)))
    }

    @Test
    fun openExisting_版本正確但缺少訂單的資料表_回傳unreadable() = runTest {
        // Given
        handle.create(ledger.location)
        handle.close()
        val driver = fileDriverFactory().open(ledger.location)
        driver.execute(identifier = null, sql = "DROP TABLE LedgerOrder", parameters = 0)
        driver.close()

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertIs<OpenDatabaseResult.Unreadable>(result)
    }

    // spectra-scenario: shared-ledger-database / The database was written by a newer version
    @Test
    fun openExisting_schema版本較新_回傳newerSchema且不升級() = runTest {
        // Given
        handle.create(ledger.location)
        saveOrders(listOf("A1"))
        handle.close()
        setSchemaVersion(ledger.location, version = 99)

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.NewerSchema(version = 99), result)
        assertEquals(99, fileDriverFactory().readSchemaVersion(ledger.location))
    }

    // spectra-scenario: shared-ledger-database / The app was terminated while the database was open
    @Test
    fun openExisting_複製未關閉的資料庫_讀得到全部訂單() = runTest {
        // Given
        handle.create(ledger.location)
        val ids = (100..149).map { "A$it" }
        saveOrders(ids)
        val copy = ledger.location("copy")
        for (suffix in listOf("", "-wal")) {
            val source = ledger.location.databasePath + suffix
            if (fileExists(source)) writeFile(copy.databasePath + suffix, readFile(source))
        }
        val copyHandle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

        // When
        val result = copyHandle.openExisting(copy)

        // Then
        assertEquals(OpenDatabaseResult.Opened, result)
        assertEquals(ids, orderIds(copyHandle))
        copyHandle.close()
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / The directory is moved while the app runs
    @Test
    fun create_目錄被改名後在原位置重建_寫入落在新的資料庫() = runTest {
        // Given
        handle.create(ledger.location)
        saveOrders(listOf("OLD"))
        val moved = ledger.location("moved")

        // When
        handle.close()
        SystemFileSystem.atomicMove(Path(ledger.location.databaseDirectory), Path(moved.databaseDirectory))
        val createResult = handle.create(ledger.location)
        saveOrders(listOf("NEW"))

        // Then
        assertEquals(CreateDatabaseResult.Created, createResult)
        assertEquals(listOf("NEW"), orderIds())
        val movedHandle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
        assertEquals(OpenDatabaseResult.Opened, movedHandle.openExisting(moved))
        assertEquals(listOf("OLD"), orderIds(movedHandle))
        movedHandle.close()
        handle.close()
    }

    @Test
    fun create_已有資料庫_回傳alreadyExists且保留資料() = runTest {
        // Given
        handle.create(ledger.location)
        saveOrders(listOf("A1"))
        handle.close()

        // When
        val result = handle.create(ledger.location)

        // Then
        assertEquals(CreateDatabaseResult.AlreadyExists, result)
        assertEquals(OpenDatabaseResult.Opened, handle.openExisting(ledger.location))
        assertEquals(listOf("A1"), orderIds())
        handle.close()
    }

    @Test
    fun create_目錄無法建立_回傳failed() = runTest {
        // Given：上層路徑是一般檔案
        writeFile(ledger.location.databaseDirectory, ByteArray(1))

        // When
        val result = handle.create(LedgerStorageLocation("${ledger.location.databaseDirectory}/nested", "photos"))

        // Then
        assertIs<CreateDatabaseResult.Failed>(result)
    }

    @Test
    fun openExisting_已經開啟_回傳alreadyOpen() = runTest {
        // Given
        handle.create(ledger.location)

        // When
        val openResult = handle.openExisting(ledger.location("other"))
        val createResult = handle.create(ledger.location("other"))

        // Then
        assertEquals(OpenDatabaseResult.AlreadyOpen, openResult)
        assertEquals(CreateDatabaseResult.AlreadyOpen, createResult)
        handle.close()
    }

    @Test
    fun read_關閉之後_回傳databaseUnavailable() = runTest {
        // Given
        handle.create(ledger.location)

        // When
        handle.close()
        val readResult = readOrderIds()
        val writeResult = handle.write { OrderRecords(it).insert(makeOrder("A1")) }

        // Then
        val unavailable = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        assertEquals(unavailable, readResult)
        assertEquals(unavailable, writeResult)
        assertEquals(QuickCheckResult.DATABASE_UNAVAILABLE, handle.quickCheck())
    }

    @OptIn(ExperimentalCoroutinesApi::class)
    @Test
    fun close_有進行中的操作_等它結束才關閉() = runTest {
        // Given
        val handle = DatabaseHandle(memoryDriverFactory(), Clock.System, StandardTestDispatcher(testScheduler))
        handle.create(ledger.location)
        val canContinue = CompletableDeferred<Unit>()
        val running = async {
            handle.read { database ->
                canContinue.await()
                OrderRecords(database).fetchAll()
            }
        }
        runCurrent()

        // When
        val closing = launch { handle.close() }
        val waiting = async { readOrderIds(handle) }
        runCurrent()
        val isClosedEarly = closing.isCompleted
        canContinue.complete(Unit)

        // Then
        assertFalse(isClosedEarly)
        assertEquals(PersistenceResult.Success(emptyList()), running.await())
        assertEquals(PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable), waiting.await())
    }

    @OptIn(ExperimentalCoroutinesApi::class)
    @Test
    fun read_呼叫端在途中取消_仍回傳結果() = runTest {
        // Given
        val handle = DatabaseHandle(memoryDriverFactory(), Clock.System, StandardTestDispatcher(testScheduler))
        handle.create(ledger.location)
        val canContinue = CompletableDeferred<Unit>()
        var result: PersistenceResult<Int>? = null
        val reading = launch {
            result = handle.read {
                canContinue.await()
                1
            }
        }
        runCurrent()

        // When
        reading.cancel()
        canContinue.complete(Unit)
        reading.join()

        // Then
        assertEquals(PersistenceResult.Success(1), result)
    }

    @Test
    fun create_真實檔案_外鍵與WAL都開啟() = runTest {
        // Given
        handle.create(ledger.location)
        handle.write { OrderRecords(it).insert(makeFullOrder("A1")) }.valueOrFail()

        // When
        handle.write { OrderRecords(it).delete("A1") }.valueOrFail()

        // Then
        assertEquals(emptyList(), handle.read { it.ledgerOrderQueries.selectItems().executeAsList() }.valueOrFail())
        handle.close()
        val driver = fileDriverFactory().open(ledger.location)
        assertEquals("wal", driver.text("PRAGMA journal_mode"))
        driver.close()
    }

    @Test
    fun write_途中失敗_沒有寫入任何資料() = runTest {
        // Given
        handle.create(ledger.location)
        val failure = PersistenceFailure.DataCorruption("LedgerOrder", "A1", "chargedAmount")

        // When
        val result = handle.write { database ->
            OrderRecords(database).insert(makeOrder("A1"))
            throw PersistenceFailureException(failure)
        }

        // Then
        assertEquals(PersistenceResult.Failure(failure), result)
        assertEquals(emptyList(), orderIds())
        handle.close()
    }

    @Test
    fun write_違反資料表的限制_回傳saveFailed() = runTest {
        // Given
        handle.create(ledger.location)
        saveOrders(listOf("A1"))

        // When
        val result = handle.write { OrderRecords(it).insert(makeOrder("A1")) }

        // Then
        assertIs<PersistenceFailure.SaveFailed>(assertIs<PersistenceResult.Failure>(result).failure)
        assertEquals(listOf("A1"), orderIds())
        handle.close()
    }

    @Test
    fun quickCheck_正常的資料庫_回傳passed() = runTest {
        // Given
        handle.create(ledger.location)
        saveOrders(listOf("A1"))

        // When
        val result = handle.quickCheck()

        // Then
        assertEquals(QuickCheckResult.PASSED, result)
        handle.close()
    }

    @Test
    fun quickCheck_帳本以外的頁面毀損_回傳damaged() = runTest {
        // Given：類別的資料在檔案最後，開啟時的查詢讀不到
        handle.create(ledger.location)
        handle.write { database -> repeat(500) { LookupRecords(database).insertCategory("Category $it") } }.valueOrFail()
        handle.close()
        val content = readFile(ledger.location.databasePath)
        content.fill(element = 0x5A, fromIndex = content.size - 4096)
        writeFile(ledger.location.databasePath, content)
        val openResult = handle.openExisting(ledger.location)

        // When
        val result = handle.quickCheck()

        // Then
        assertEquals(OpenDatabaseResult.Opened, openResult)
        assertEquals(QuickCheckResult.DAMAGED, result)
        handle.close()
    }

    private suspend fun saveOrders(ids: List<String>) {
        val result = handle.write { database ->
            val records = OrderRecords(database)
            ids.forEach { records.insert(makeOrder(it)) }
        }
        assertEquals(PersistenceResult.Success(Unit), result)
    }

    private suspend fun readOrderIds(source: DatabaseHandle = handle): PersistenceResult<List<String>> =
        source.read { database -> OrderRecords(database).fetchAll().map { it.id } }

    private suspend fun orderIds(source: DatabaseHandle = handle): List<String> =
        assertIs<PersistenceResult.Success<List<String>>>(readOrderIds(source)).value

    private fun setSchemaVersion(location: LedgerStorageLocation, version: Int) {
        val driver = fileDriverFactory().open(location)
        driver.execute(null, "PRAGMA user_version = $version", 0)
        driver.close()
    }
}
