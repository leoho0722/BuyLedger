@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlin.test.AfterTest
import kotlin.test.Test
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
        val content = readFile(ledger.location.databasePath)
        content.fill(element = 0x5A, fromIndex = content.size - 4096)
        writeFile(ledger.location.databasePath, content)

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
    private fun makeHandle(schema: NextVersionSchema) =
        DatabaseHandle(fileDriverFactory(schema), Clock.System, Dispatchers.Default)

    /** 以目前的 schema 建立有兩筆訂單與許多類別的帳本，再關閉 */
    private suspend fun createOldLedger() {
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
        handle.create(ledger.location)
        handle
            .write { database ->
                listOf("A1", "A2").forEach { OrderRecords(database).insert(makeOrder(it)) }
                repeat(500) { LookupRecords(database).insertCategory("Category $it") }
            }.valueOrFail()
        handle.close()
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
