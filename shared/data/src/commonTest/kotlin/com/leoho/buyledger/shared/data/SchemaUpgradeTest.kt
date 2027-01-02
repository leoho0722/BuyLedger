@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlSchema
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Clock

/** 以真實檔案測試開啟版本較舊的帳本 */
class SchemaUpgradeTest {

    /** 測試用的暫存帳本，資料庫與照片都放在它的目錄裡 */
    private val ledger = TemporaryLedger()

    /** 刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // spectra-scenario: shared-ledger-database / Upgrading a filled ledger
    /** 驗證第 1 版的帳本升級後只少了兩張遷移用的表，其他資料表的每一列與照片檔都相同 */
    @Test
    fun openExisting_第1版的帳本_只移除兩張遷移用的表() = runTest {
        // Given
        createFirstVersionLedger()
        val photo = "${ledger.location.photosDirectory}/photo"
        writeFile(photo, byteArrayOf(1, 2, 3))
        val original = tableContents(FirstVersionSchema())
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.Opened, result)
        handle.close()
        assertEquals(2, fileDriverFactory().readSchemaVersion(ledger.location))
        assertEquals(emptyList(), original.filterValues { it.isEmpty() }.keys.toList(), "有資料表沒有資料可以比對")
        assertEquals(original - setOf("MigrationMeta", "MigrationIssue"), tableContents(LedgerDatabase.Schema))
        assertContentEquals(byteArrayOf(1, 2, 3), readFile(photo))
    }

    /** 驗證第 1 版的帳本有一頁毀損時回報毀損，而且維持第 1 版 */
    @Test
    fun openExisting_第1版的帳本有一頁毀損_不升級() = runTest {
        // Given
        createOldLedger(FirstVersionSchema())
        damageLastPage()

        // When
        val result = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
            .openExisting(ledger.location)

        // Then
        assertEquals(UnreadableReason.DAMAGED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
        assertEquals(1, fileDriverFactory().readSchemaVersion(ledger.location))
    }

    // spectra-scenario: shared-ledger-database / A build that only knows version 1 opens the ledger
    /** 驗證只認得第 1 版的 App 開啟升級後的帳本時回報版本較新，檔案不變 */
    @Test
    fun openExisting_只認得第1版_回報版本較新而且檔案不變() = runTest {
        // Given
        createOldLedger()
        val content = readFile(ledger.location.databasePath)

        // When
        val result = makeHandle(FirstVersionSchema()).openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.NewerSchema(version = 2), result)
        assertContentEquals(content, readFile(ledger.location.databasePath))
    }

    /** 驗證通過檢查後升級，訂單都還在 */
    @Test
    fun openExisting_版本較舊_升級後訂單都還在() = runTest {
        // Given
        createOldLedger()
        val handle = makeHandle(NextVersionSchema())

        // When
        val result = handle.openExisting(ledger.location)

        // Then
        assertEquals(OpenDatabaseResult.Opened, result)
        assertEquals(listOf("A1", "A2"), orderIds(handle))
        handle.close()
        assertEquals(LedgerDatabase.Schema.version + 1, fileDriverFactory().readSchemaVersion(ledger.location))
    }

    // spectra-scenario: shared-ledger-database / The upgrade does not complete
    /** 驗證升級途中失敗時回報沒有升級完成，檔案維持原本的版本與內容，再試一次可以升級 */
    @Test
    fun openExisting_升級途中失敗_維持原本的版本與內容() = runTest {
        // Given
        createOldLedger()
        val failing = makeHandle(NextVersionSchema(failure = IllegalStateException("空間不足")))

        // When
        val result = failing.openExisting(ledger.location)

        // Then
        assertEquals(UnreadableReason.NOT_UPGRADED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
        assertEquals(LedgerDatabase.Schema.version, fileDriverFactory().readSchemaVersion(ledger.location))
        val retried = makeHandle(NextVersionSchema())
        assertEquals(OpenDatabaseResult.Opened, retried.openExisting(ledger.location))
        assertEquals(listOf("A1", "A2"), orderIds(retried))
        retried.close()
    }

    // spectra-scenario: shared-ledger-database / A damaged file with an older version
    /** 驗證升級不會讀到的資料頁毀損時回報毀損，而且沒有升級 */
    @Test
    fun openExisting_版本較舊而且資料頁毀損_不升級() = runTest {
        // Given：類別的資料在檔案最後，升級與開啟時的查詢都不會讀到
        createOldLedger()
        damageLastPage()

        // When
        val result = makeHandle(NextVersionSchema()).openExisting(ledger.location)

        // Then
        assertEquals(UnreadableReason.DAMAGED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
        assertEquals(LedgerDatabase.Schema.version, fileDriverFactory().readSchemaVersion(ledger.location))
    }

    /** 驗證升級之前的檢查沒有執行完時當成這次打不開，而且沒有升級 */
    @Test
    fun openExisting_升級前沒有檢查完_當成這次打不開() = runTest {
        // Given
        createOldLedger()
        val base = fileDriverFactory(NextVersionSchema())
        val factory = object : WrappingDriverFactory(base, wrap = { it }) {
            override fun isIntact(location: LedgerStorageLocation): Boolean = error("讀寫錯誤")
        }

        // When
        val result = DatabaseHandle(factory, Clock.System, Dispatchers.Default).openExisting(ledger.location)

        // Then
        assertEquals(UnreadableReason.NOT_OPENED, assertIs<OpenDatabaseResult.Unreadable>(result).reason)
        assertEquals(LedgerDatabase.Schema.version, fileDriverFactory().readSchemaVersion(ledger.location))
    }

    /** 驗證啟動準備的入口把沒有升級完成和毀損分開回報，並帶有例外的型別 */
    @Test
    fun openAndCheck_升級途中失敗_回報沒有升級完成() = runTest {
        // Given
        createOldLedger()
        val handle = makeHandle(NextVersionSchema(failure = IllegalStateException("空間不足")))

        // When
        val result = makeLaunchLedger(handle, ledger.location).openAndCheck()

        // Then
        val expected = LaunchLedgerResult.Failed(LaunchFailureReason.NOT_UPGRADED, errorType = "IllegalStateException")
        assertEquals(expected, result)
    }

    /**
     * 以指定的 schema 開啟帳本的連線
     *
     * @param schema 建立與升級使用的 schema
     * @return 還沒有開啟的連線
     */
    private fun makeHandle(schema: SqlSchema<QueryResult.Value<Unit>>) =
        DatabaseHandle(fileDriverFactory(schema), Clock.System, Dispatchers.Default)

    /**
     * 建立有兩筆訂單與許多類別的帳本，再關閉
     *
     * @param schema 建立使用的 schema，預設是目前的版本
     */
    private suspend fun createOldLedger(schema: SqlSchema<QueryResult.Value<Unit>> = LedgerDatabase.Schema) {
        val handle = makeHandle(schema)
        handle.create(ledger.location)
        handle
            .write { database ->
                listOf("A1", "A2").forEach { OrderRecords(database).insert(makeOrder(it)) }
                repeat(500) { LookupRecords(database).insertCategory("Category $it") }
            }.valueOrFail()
        handle.close()
    }

    /** 建立每一張資料表都有資料的第 1 版帳本，再關閉 */
    private suspend fun createFirstVersionLedger() {
        val handle = makeHandle(FirstVersionSchema())
        handle.create(ledger.location)
        assertEquals(InsertDatasetResult.Inserted, LedgerDatasetRepository(handle).insertAll(makeFullDataset()))
        handle.close()
        val driver = fileDriverFactory(FirstVersionSchema()).open(ledger.location)
        listOf(
            "INSERT INTO CurrencyMetadata(code, lastUpdated) VALUES ('USD', 1), ('JPY', 1)",
            "INSERT INTO MigrationMeta VALUES ('importCompletedAt', '1'), ('primarySwitchedAt', '2')",
            "INSERT INTO MigrationIssue(createdAt, code, entity, reference, detail) VALUES (1, 'a', 'order', 'A1', '')",
        ).forEach { driver.execute(identifier = null, sql = it, parameters = 0) }
        driver.close()
    }

    /** 覆寫檔案的最後一頁；類別的資料在這裡，升級與開啟時的查詢都不會讀到 */
    private fun damageLastPage() {
        val content = readFile(ledger.location.databasePath)
        content.fill(element = 0x5A, fromIndex = content.size - 4096)
        writeFile(ledger.location.databasePath, content)
    }

    /**
     * 讀出關閉中的帳本每一張資料表的內容
     *
     * @param schema 和檔案同版本的 schema，開啟時才不會升級
     * @return 以資料表名稱為鍵的資料列
     */
    private fun tableContents(schema: SqlSchema<QueryResult.Value<Unit>>): Map<String, List<List<String?>>> {
        val driver = fileDriverFactory(schema).open(ledger.location)
        return driver.tableContents().also { driver.close() }
    }

    /**
     * 讀取全部訂單編號
     *
     * @param handle 要讀取的連線
     * @return 全部訂單編號
     */
    private suspend fun orderIds(handle: DatabaseHandle): List<String> =
        handle.read { database -> OrderRecords(database).fetchAll().map { it.id } }.valueOrFail()
}
