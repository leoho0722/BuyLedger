@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.SqlDriver
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Clock
import kotlinx.cinterop.ByteVar
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.allocArray
import kotlinx.cinterop.memScoped
import kotlinx.cinterop.toKString
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import platform.posix.F_GETPATH
import platform.posix.PATH_MAX
import platform.posix.fcntl
import platform.posix.getdtablesize

class NativeDriverFactoryTest {

    private val ledger = TemporaryLedger()

    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    @Test
    fun open_文字含有NUL字元_寫入失敗而不是截斷() = runTest {
        // Given
        val handle = DatabaseHandle(NativeDriverFactory(), Clock.System, Dispatchers.Default)
        handle.create(ledger.location)

        // When
        val failure = handle.write { OrderRecords(it).insert(makeOrder("A1").copy(notes = "a\u0000b")) }.failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals(emptyList(), handle.read { OrderRecords(it).fetchAll() }.valueOrFail())
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / A commit waits for the storage device
    /** 交易內使用寫入的連線，交易外的查詢使用另一條只讀的連線 */
    @Test
    fun open_寫入與讀取的連線_提交時都等內容寫進儲存裝置() = runTest {
        // Given
        val handle = DatabaseHandle(NativeDriverFactory(), Clock.System, Dispatchers.Default)
        handle.create(ledger.location)
        handle.close()

        // When
        val driver = NativeDriverFactory().open(ledger.location)
        val reading = driver.durabilitySettings()
        val writing = LedgerDatabase(driver).transactionWithResult { driver.durabilitySettings() }
        driver.close()

        // Then
        val expected = mapOf("journal_mode" to "wal", "synchronous" to "2", "fullfsync" to "1")
        assertEquals(expected, reading)
        assertEquals(expected, writing)
    }

    @Test
    fun openExisting與create_檔案毀損_不留下開啟的檔案() = runTest {
        // Given
        writeFile(ledger.location.databasePath, ByteArray(4_096) { 0x5A })
        val handle = DatabaseHandle(NativeDriverFactory(), Clock.System, Dispatchers.Default)

        // When
        val opened = handle.openExisting(ledger.location)
        val created = handle.create(ledger.location)

        // Then
        assertIs<OpenDatabaseResult.Unreadable>(opened)
        assertEquals(CreateDatabaseResult.AlreadyExists, created)
        assertEquals(emptyList(), openFilePaths().filter { ledger.location.databasePath in it })
    }

    private fun SqlDriver.durabilitySettings(): Map<String, String?> =
        listOf("journal_mode", "synchronous", "fullfsync").associateWith { text("PRAGMA $it") }

    /** 這個行程開啟中的檔案 */
    @OptIn(ExperimentalForeignApi::class)
    private fun openFilePaths(): List<String> = memScoped {
        val buffer = allocArray<ByteVar>(PATH_MAX)
        (0 until getdtablesize()).mapNotNull { descriptor ->
            if (fcntl(descriptor, F_GETPATH, buffer) == 0) buffer.toKString() else null
        }
    }
}
