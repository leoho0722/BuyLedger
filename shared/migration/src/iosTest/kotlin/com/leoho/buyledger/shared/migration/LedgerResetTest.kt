@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.toLedgerOrder
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.test.runTest

/** 移開共用資料庫的單元測試；清空的規則在 [LegacyImportSessionTest] 驗證 */
class LedgerResetTest {

    private val targetName = "BuyLedger-shared-retired-20261223T000000Z"

    // spectra-scenario: legacy-store-import / Moving the shared database aside
    @Test
    fun moveAside_帳本有資料_移開整個目錄並只帶走規定的狀態() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)
            val orders = OrderRepository(handle)
            val photoNames = storedPhotoNames()
            val issues = status().issues

            // When
            val result = reset.moveAside(targetName)

            // Then
            assertEquals(MoveAsideResult.MOVED, result)
            assertMoved(issues)
            assertEquals(emptySet(), storedPhotoNames())

            // 既有的 repository 寫進新的資料庫，被移開的那一份不變
            orders.saveOrder(OrderInput(makeRawOrder("N1").toLedgerOrder().valueOrFail(), emptyList())).valueOrFail()
            assertEquals(listOf("N1"), orders.fetchOrders().valueOrFail().map { it.id })
            withRetired { retired ->
                assertEquals(photoNames, retired.storedPhotoNames())
                assertEquals(content.counts, retired.status().recordCounts)
            }
        }
    }

    // spectra-scenario: legacy-store-import / The move is interrupted between any two steps
    @Test
    fun moveAside_每一步之後中斷_再呼叫一次得到相同的結果() = runTest {
        val content = TestImport()
        val source = content.source()
        for (completedSteps in 1..3) {
            withTestLedger {
                // Given
                fill(content, source)
                val issues = status().issues
                handle.moveDirectory(location, "$root/$targetName").valueOrFail()
                if (completedSteps >= 2) assertEquals(CreateDatabaseResult.Created, handle.create(location))
                if (completedSteps >= 3) assertEquals(MoveAsideResult.MOVED, reset.moveAside(targetName))
                handle.close()

                // When
                val result = reset.moveAside(targetName)

                // Then
                assertEquals(MoveAsideResult.MOVED, result)
                assertMoved(issues)
                withRetired { assertEquals(content.counts, it.status().recordCounts) }
            }
        }
    }

    // spectra-scenario: legacy-store-import / The shared database cannot be opened
    @Test
    fun moveAside_資料庫打不開_照樣移開並記下遺失的狀態() = runTest {
        withTestLedger {
            // Given
            val databasePath = "${location.databaseDirectory}/BuyLedger-shared.db"
            writeFile(databasePath, "not a database".repeat(100))
            assertIs<OpenLedgerResult.Unreadable>(ledger.open())

            // When
            val results = List(2) { reset.moveAside(targetName) }

            // Then
            assertEquals(listOf(MoveAsideResult.MOVED, MoveAsideResult.MOVED), results)
            val issue = status().issues.single()
            assertEquals("migrationMetaLost" to targetName, issue.code to issue.reference)
            assertEquals("not a database".repeat(100), readFile("$root/$targetName/BuyLedger-shared.db"))
        }
    }

    @Test
    fun moveAside_還沒有資料庫_建立空的資料庫() = runTest {
        withTestLedger {
            // When
            writeFile("$root/other", "")
            val result = reset.moveAside(targetName)

            // Then
            assertEquals(MoveAsideResult.MOVED, result)
            assertEquals(emptyList(), status().issues)
            assertFalse(fileExists("$root/$targetName"))
        }
    }

    @Test
    fun moveAside_目標名稱不能用_不更動資料庫() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            assertEquals(ImportOutcome.COMPLETED, import(content, source))

            for (name in listOf("", ".", "..", "a/b", "../outside", "BuyLedger-shared")) {
                // When
                val result = reset.moveAside(name)

                // Then
                assertEquals(MoveAsideResult.DIRECTORY_NOT_MOVED, result, name)
                assertEquals(content.counts, status().recordCounts, name)
            }
        }
    }

    @Test
    fun moveAside_照片不在資料庫目錄_不移開() = runTest {
        withTestLedger {
            // Given
            val separated = LedgerStorageLocation("$root/separated", "$root/separated-photos")
            assertEquals(CreateDatabaseResult.Created, handle.create(separated))
            val separatedReset = makeLedgerReset(handle, separated, clock, ::makeHandle)

            // When
            val result = separatedReset.moveAside(targetName)

            // Then
            assertEquals(MoveAsideResult.DIRECTORY_NOT_MOVED, result)
            assertTrue(fileExists("${separated.databaseDirectory}/BuyLedger-shared.db"))
        }
    }

    @Test
    fun moveAside_無法建立新的資料庫_排除原因後可以接著做() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)
            val issues = status().issues
            handle.moveDirectory(location, "$root/$targetName").valueOrFail()
            writeFile(location.databaseDirectory, "blocks the directory")

            // When
            val blocked = reset.moveAside(targetName)
            deleteFile(location.databaseDirectory)
            val resumed = reset.moveAside(targetName)

            // Then
            assertEquals(MoveAsideResult.DATABASE_NOT_CREATED, blocked)
            assertEquals(MoveAsideResult.MOVED, resumed)
            assertMoved(issues)
        }
    }

    /** 匯入 [content]，並讓每一個鍵都有值、另有兩個問題 */
    private suspend fun MigrationTestLedger.fill(content: TestImport, source: ImportSource) {
        assertEquals(ImportOutcome.COMPLETED, import(content, source))
        state.update(MigrationMetaKey.entries.associateWith { "1" }).valueOrFail()
        assertTrue(
            ledger.addIssues(
                listOf(MigrationFinding("first", "order", "A1", ""), MigrationFinding("second", "order", "A2", "")),
            ),
        )
    }

    /** 新的資料庫是空的，只有規定的鍵與全部的問題 */
    private suspend fun MigrationTestLedger.assertMoved(issues: List<RecordedIssue>) {
        val values = state.values().valueOrFail()
        assertEquals(
            setOf(
                MigrationMetaKey.IMPORT_LAST_OUTCOME,
                MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES,
                MigrationMetaKey.SHADOW_STARTED_AT,
                MigrationMetaKey.SHADOW_WRITE_COUNT,
                MigrationMetaKey.SHADOW_CHECK_COUNT,
                MigrationMetaKey.SHADOW_MISMATCH_COUNT,
                MigrationMetaKey.SHADOW_QUEUE_LOST_COUNT,
                MigrationMetaKey.SHADOW_LAST_CHECK_AT,
                MigrationMetaKey.SHADOW_LAST_CHECK_RESULT,
                MigrationMetaKey.FORMULA_CHECK_COUNT,
                MigrationMetaKey.FORMULA_MISMATCH_COUNT,
                MigrationMetaKey.FORMULA_LAST_CHECK_AT,
                MigrationMetaKey.ALIGNMENT_COUNT,
                MigrationMetaKey.ALIGNMENT_LAST_AT,
                MigrationMetaKey.ALIGNMENT_LAST_RESULT,
            ),
            values.keys,
        )
        assertEquals(emptyCounts, status().recordCounts)
        assertNull(status().importCompletedAtEpochMillis)
        assertEquals(issues, status().issues)
    }

    /** 開啟被移開的資料庫 */
    private suspend fun MigrationTestLedger.withRetired(block: suspend (RetiredLedger) -> Unit) {
        val retired = RetiredLedger(this, "$root/$targetName")
        assertEquals(OpenDatabaseResult.Opened, retired.handle.openExisting(retired.location))
        block(retired)
        retired.handle.close()
    }

    private class RetiredLedger(ledger: MigrationTestLedger, directory: String) {
        val location = LedgerStorageLocation(directory, "$directory/OrderPhotos")
        val handle = ledger.makeHandle()
        private val ledger = makeMigrationLedger(handle, location, ledger.clock)
        suspend fun status() = checkNotNull(ledger.status())
        fun storedPhotoNames() = storedPhotoNames(location)
    }
}
