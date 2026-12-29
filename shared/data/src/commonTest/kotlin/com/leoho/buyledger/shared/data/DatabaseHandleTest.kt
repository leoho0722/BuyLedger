@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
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
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Clock

/** 以真實檔案執行 */
class DatabaseHandleTest {

    /** 測試用的暫存帳本，資料庫與照片都放在它的目錄裡 */
    private val ledger = TemporaryLedger()

    /** 以真實檔案執行的 [DatabaseHandle] */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // spectra-scenario: shared-ledger-database / Opening a missing database
    /** 驗證資料庫不存在時回傳 [OpenDatabaseResult.Missing]，而且不建立目錄 */
    @Test
    fun openExisting_檔案不存在_回傳missing且不建立任何檔案() = runTest {
        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.Missing, result)
        assertFalse(fileExists(ledger.location.databaseDirectory))
    }

    // spectra-scenario: shared-ledger-database / Creation was interrupted
    /** 驗證 0 位元組的檔案回傳 [OpenDatabaseResult.Missing]，開啟時不建立資料表，之後仍可以建立 */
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

    /** 驗證建立到一半只留下檔頭的檔案回傳 [OpenDatabaseResult.Missing]，照片目錄裡只有暫存檔時也一樣，之後仍可以建立 */
    @Test
    fun openExisting_建立到一半只有檔頭_回傳missing且之後可以建立() = runTest {
        // Given
        writeHeaderOnly(ledger.location)
        writeFile("${ledger.location.photoStagingDirectory}/photo", byteArrayOf(1))

        // When
        val openResult = handle.openExisting(ledger.location)
        val createResult = handle.create(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.Missing, openResult)
        assertEquals(CreateDatabaseResult.Created, createResult)
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / The database file lost its content
    /** 驗證 0 位元組的檔案旁邊有照片時回傳 [OpenDatabaseResult.ContentLost]，而且不更動檔案與照片 */
    @Test
    fun openExisting_檔案是0位元組但有照片_回傳contentLost且不更動檔案() = runTest {
        // Given
        writeFile(ledger.location.databasePath, ByteArray(0))
        val photo = "${ledger.location.photosDirectory}/photo"
        writeFile(photo, byteArrayOf(1))

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.ContentLost, result)
        assertEquals(0, readFile(ledger.location.databasePath).size)
        assertTrue(fileExists(photo))
    }

    /** 驗證檔案只有檔頭、沒有 schema，但有照片時回傳 [OpenDatabaseResult.ContentLost] */
    @Test
    fun openExisting_只有檔頭但有照片_回傳contentLost() = runTest {
        // Given
        writeHeaderOnly(ledger.location)
        writeFile("${ledger.location.photosDirectory}/photo", byteArrayOf(1))

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.ContentLost, result)
    }

    /** 驗證 0 位元組的檔案旁邊有還沒併入的 `-wal` 時回傳 [OpenDatabaseResult.ContentLost]，而且保留 `-wal` */
    @Test
    fun openExisting_檔案是0位元組但wal有內容_回傳contentLost且保留wal() = runTest {
        // Given
        val log = "${ledger.location.databasePath}-wal"
        writeFile(ledger.location.databasePath, ByteArray(0))
        writeFile(log, byteArrayOf(1, 2, 3))

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.ContentLost, result)
        assertEquals(3, readFile(log).size)
    }

    // spectra-scenario: shared-ledger-database / The database file is missing but photos remain
    /** 驗證資料庫檔案不見了但有照片時回傳 [OpenDatabaseResult.ContentLost]，而且不建立檔案；換成 `-wal` 有內容時也一樣 */
    @Test
    fun openExisting_檔案不存在但有照片或wal_回傳contentLost且不建立檔案() = runTest {
        val leftovers = listOf("${ledger.location.photosDirectory}/photo", "${ledger.location.databasePath}-wal")
        for (path in leftovers) {
            // Given
            writeFile(path, byteArrayOf(1))

            // When
            val result = handle.openExisting(ledger.location)

            // Then
            assertEquals(OpenDatabaseResult.ContentLost, result, path)
            assertFalse(fileExists(ledger.location.databasePath))
            assertEquals(1, readFile(path).size)
            SystemFileSystem.delete(Path(path))
        }
        assertEquals(OpenDatabaseResult.Missing, handle.openExisting(ledger.location))
    }

    /** 驗證資料庫已開啟時，移動目錄會先關閉連線，再把整個目錄 (包括照片) 改名 */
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

    /** 驗證目標目錄已存在或來源不存在時回傳成功，而且不更動任何檔案 */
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

    /** 驗證目標的上層路徑是一般檔案時，改名失敗並回傳 [PersistenceFailure.SaveFailed]，原本的資料庫檔案仍在 */
    @Test
    fun moveDirectory_無法改名_回傳失敗() = runTest {
        // Given
        handle.create(ledger.location)
        writeFile(ledger.location("blocked").databaseDirectory, ByteArray(1))

        // When
        val result = handle.moveDirectory(ledger.location, ledger.location("blocked/child").databaseDirectory)

        // Then
        assertIs<PersistenceFailure.SaveFailed>(result.failureOrFail())
        assertTrue(fileExists(ledger.location.databasePath))
    }

    /** 驗證建立、關閉、開啟與移開資料庫之後變更序號各前進一次；沒有換成另一份內容時不變 */
    @Test
    fun changes_資料庫開關或移開_變更序號前進() = runTest {
        // Given
        val sequences = mutableListOf(handle.changes.sequence.value)
        val target = ledger.location("moved")

        // When
        handle.openExisting(ledger.location)
        sequences += handle.changes.sequence.value
        handle.create(ledger.location)
        sequences += handle.changes.sequence.value
        handle.create(ledger.location)
        sequences += handle.changes.sequence.value
        handle.close()
        sequences += handle.changes.sequence.value
        handle.close()
        sequences += handle.changes.sequence.value
        handle.openExisting(ledger.location)
        sequences += handle.changes.sequence.value
        handle.moveDirectory(ledger.location, target.databaseDirectory).valueOrFail()
        sequences += handle.changes.sequence.value

        // Then
        assertEquals(listOf(0L, 0L, 1L, 1L, 2L, 2L, 3L, 4L), sequences)
    }

    // spectra-scenario: shared-ledger-database / Opening a truncated file
    /** 驗證檔案被截斷時回傳 [OpenDatabaseResult.Unreadable]，原因是檔案毀損，之後的讀取回報資料庫無法使用 */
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
        assertEquals(UnreadableReason.DAMAGED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
        assertEquals(PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable), readOrderIds())
    }

    /** 驗證不是資料庫的檔案以毀損回傳 [OpenDatabaseResult.Unreadable]，建立時回傳 [CreateDatabaseResult.AlreadyExists]，而且不更動檔案內容 */
    @Test
    fun openExisting_檔案不是資料庫_回傳unreadable且不更動檔案() = runTest {
        // Given
        val content = "這不是資料庫，只是一段夠長的文字，長度超過 SQLite 的檔頭 100 個位元組".encodeToByteArray()
        writeFile(ledger.location.databasePath, content)

        // When
        val openResult = handle.openExisting(ledger.location)
        val createResult = handle.create(ledger.location)

        // Then
        assertEquals(UnreadableReason.DAMAGED, assertIs<OpenDatabaseResult.Unreadable>(openResult).reason)
        assertEquals(CreateDatabaseResult.AlreadyExists, createResult)
        assertTrue(content.contentEquals(readFile(ledger.location.databasePath)))
    }

    // spectra-scenario: shared-ledger-database / The system cannot open the file
    /** 驗證系統打不開檔案時回傳 [OpenDatabaseResult.Unreadable]，但不當成檔案毀損 */
    @Test
    fun openExisting_系統打不開檔案_不當成毀損() = runTest {
        // Given：資料庫檔案的位置是目錄
        SystemFileSystem.createDirectories(Path(ledger.location.databasePath))

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(UnreadableReason.NOT_OPENED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
    }

    /** 驗證 schema 版本正確但缺少訂單資料表時，回傳 [OpenDatabaseResult.Unreadable]，SQLite 沒有回報毀損所以不當成毀損 */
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
        assertEquals(UnreadableReason.NOT_OPENED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
    }

    // spectra-scenario: shared-ledger-database / The database was written by a newer version
    /** 驗證 schema 版本比程式的新時回傳 [OpenDatabaseResult.NewerSchema]，而且不升級檔案 */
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
    /** 驗證複製沒有關閉的資料庫與 `-wal` 檔之後，開啟複本可以讀到全部訂單 */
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
    /** 驗證目錄改名後，在原位置建立的是新的資料庫，寫入不會落在改名後的資料庫 */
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

    /** 驗證已有資料庫時 [DatabaseHandle.create] 回傳 [CreateDatabaseResult.AlreadyExists]，而且保留原有的資料 */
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

    /** 驗證上層路徑是一般檔案、目錄無法建立時回傳 [CreateDatabaseResult.Failed] */
    @Test
    fun create_目錄無法建立_回傳failed() = runTest {
        // Given：上層路徑是一般檔案
        writeFile(ledger.location.databaseDirectory, ByteArray(1))
        val directory = "${ledger.location.databaseDirectory}/nested"

        // When
        val result = handle.create(LedgerStorageLocation(directory, "$directory/photos"))

        // Then
        assertIs<CreateDatabaseResult.Failed>(result)
    }

    /** 驗證已經開啟資料庫時，再次開啟或建立都回傳 `AlreadyOpen` */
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

    /** 驗證關閉之後讀寫都回傳 [PersistenceFailure.DatabaseUnavailable]，檢查資料庫時回傳 [QuickCheckResult.DATABASE_UNAVAILABLE] */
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

    /** 驗證關閉會等進行中的讀取結束，排在後面的讀取回傳 [PersistenceFailure.DatabaseUnavailable] */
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

    /** 驗證讀取途中呼叫端取消時，讀取仍會完成並回傳結果 */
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

    /** 驗證真實檔案的連線開啟外鍵與 WAL：刪除訂單時商品項目一併刪除，重新開啟後日誌模式仍是 `wal` */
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

    /** 驗證寫入途中丟出 [PersistenceFailureException] 時，交易整個復原，沒有寫入任何訂單，並回傳該失敗原因 */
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

    /** 驗證違反資料表的限制 (重複的訂單編號) 時回傳 [PersistenceFailure.SaveFailed]，原有的訂單不變 */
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

    /** 驗證正常的資料庫通過 `PRAGMA quick_check`，回傳 [QuickCheckResult.PASSED] */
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

    /** 驗證開啟之後商品類別的資料頁毀損時，兩種檢查都回報毀損 */
    @Test
    fun quickCheck_帳本以外的頁面毀損_回傳damaged() = runTest {
        // Given：類別的資料在檔案最後，開啟時的查詢只讀訂單，不會留在這個連線的快取
        handle.create(ledger.location)
        handle
            .write { database ->
                repeat(500) { LookupRecords(database).insertCategory("Category $it") }
            }.valueOrFail()
        handle.close()
        assertEquals(OpenDatabaseResult.Opened, handle.openExisting(ledger.location))
        val content = readFile(ledger.location.databasePath)
        content.fill(element = 0x5A, fromIndex = content.size - 4096)
        writeFile(ledger.location.databasePath, content)

        // When
        val result = handle.quickCheck()
        val detailedResult = handle.checkIntegrity()

        // Then
        assertEquals(QuickCheckResult.DAMAGED, result)
        assertEquals(IntegrityCheckResult.DAMAGED, detailedResult)
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / The integrity check does not complete
    /** 驗證檢查途中失敗時，由驅動判斷是檔案毀損還是沒有檢查完；[DatabaseHandle.quickCheck] 兩種都回報毀損 */
    @Test
    fun checkIntegrity_檢查途中失敗_區分毀損與沒有檢查完() = runTest {
        for ((isDamaged, expected) in listOf(
            true to IntegrityCheckResult.DAMAGED,
            false to IntegrityCheckResult.NOT_COMPLETED,
        )) {
            // Given
            val handle = DatabaseHandle(FailingCheckDriverFactory(isDamaged), Clock.System, Dispatchers.Default)
            handle.create(ledger.location)

            // When
            val result = handle.checkIntegrity()
            val simpleResult = handle.quickCheck()

            // Then
            assertEquals(expected, result)
            assertEquals(QuickCheckResult.DAMAGED, simpleResult)
            handle.close()
        }
    }

    /**
     * 寫入編號為 [ids] 的測試訂單，寫入失敗時測試失敗
     *
     * @param ids 要寫入的訂單編號
     */
    private suspend fun saveOrders(ids: List<String>) {
        val result = handle.write { database ->
            val records = OrderRecords(database)
            ids.forEach { records.insert(makeOrder(it)) }
        }
        assertEquals(PersistenceResult.Success(Unit), result)
    }

    /**
     * 讀取 [source] 的全部訂單編號
     *
     * @param source 要讀取的連線，預設為 [handle]
     * @return 全部訂單編號，依訂單日期由新到舊，日期相同時依編號；讀取失敗時是失敗原因
     */
    private suspend fun readOrderIds(source: DatabaseHandle = handle): PersistenceResult<List<String>> =
        source.read { database -> OrderRecords(database).fetchAll().map { it.id } }

    /**
     * 讀取 [source] 的全部訂單編號，讀取失敗時測試失敗
     *
     * @param source 要讀取的連線，預設為 [handle]
     * @return 全部訂單編號，順序與 [readOrderIds] 相同
     */
    private suspend fun orderIds(source: DatabaseHandle = handle): List<String> =
        assertIs<PersistenceResult.Success<List<String>>>(readOrderIds(source)).value

    /**
     * 留下建立資料庫時在寫入 schema 之前中斷的檔案
     *
     * @param location 資料庫與照片的位置
     */
    private fun writeHeaderOnly(location: LedgerStorageLocation) {
        // 讀取版本的連線不一定會寫入檔案，所以直接寫出 SQLite 的格式：一頁 4,096 個位元組，日誌模式是 WAL
        val page = ByteArray(4_096)
        val fileHeader = "SQLite format 3\u0000".encodeToByteArray() + byteArrayOf(0x10, 0, 2, 2, 0, 64, 32, 32)
        // 接在 100 個位元組的檔頭之後，代表沒有任何資料表
        val emptyTableList = byteArrayOf(0x0D, 0, 0, 0, 0, 0x10)
        fileHeader.copyInto(page)
        emptyTableList.copyInto(page, destinationOffset = 100)
        writeFile(location.databasePath, page)
        assertEquals(0, fileDriverFactory().readSchemaVersion(location))
    }

    /**
     * 把 [location] 的 schema 版本寫成 [version]
     *
     * @param location 資料庫與照片的位置
     * @param version 要寫入的 schema 版本
     */
    private fun setSchemaVersion(location: LedgerStorageLocation, version: Int) {
        val driver = fileDriverFactory().open(location)
        driver.execute(null, "PRAGMA user_version = $version", 0)
        driver.close()
    }

    /**
     * 只有完整性檢查會失敗的記憶體連線
     *
     * @property isDamaged 失敗時是否代表檔案毀損
     */
    private class FailingCheckDriverFactory(private val isDamaged: Boolean) : DriverFactory() {

        /** 實際建立連線的工廠 */
        private val base = memoryDriverFactory()

        /**
         * 讀取記憶體資料庫的版本
         *
         * @param location 資料庫與照片的位置
         * @return 和 [base] 相同
         */
        override fun readSchemaVersion(location: LedgerStorageLocation) = base.readSchemaVersion(location)

        /**
         * 開啟記憶體的資料庫
         *
         * @param location 資料庫與照片的位置
         * @return 執行 `PRAGMA quick_check` 會失敗的連線
         */
        override fun open(location: LedgerStorageLocation) =
            FailingQueryDriver(base.open(location)).apply { failingSql = "PRAGMA quick_check" }

        /**
         * 判斷是否毀損
         *
         * @param error 開啟或讀取時丟出的例外
         * @return [isDamaged]
         */
        override fun indicatesDamage(error: Throwable) = isDamaged
    }
}
