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

    /** 移開後的目錄名，測試中固定使用這個名稱 */
    private val targetName = "BuyLedger-shared-retired-20261223T000000Z"

    // spectra-scenario: legacy-store-import / Moving the shared database aside
    /** 驗證有資料的帳本移開後整個目錄改名，新的資料庫只沿用規定的狀態與全部問題且沒有紀錄，被移開的資料庫的照片與筆數不變 */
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
    /** 驗證在改名、建立新的資料庫或整個移開完成之後中斷，再以同一個名稱呼叫一次，都得到移開完成且內容符合預期 */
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
    /** 驗證資料庫打不開時照樣移開，新的資料庫記下遺失狀態的問題，再呼叫一次不重複記錄，被移開的檔案不變 */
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

    /** 驗證還沒有資料庫時移開回傳 `MOVED`，只建立空的資料庫，而且不產生改名後的目錄 */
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

    /** 驗證目錄名稱是空字串、`.`、`..`、含 `/` 或與資料庫目錄同名時，回傳 `DIRECTORY_NOT_MOVED` 且資料庫不變 */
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

    /** 驗證照片目錄不在資料庫目錄裡時回傳 `DIRECTORY_NOT_MOVED`，資料庫仍在原來的位置 */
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

    /** 驗證無法建立新的資料庫時回傳 `DATABASE_NOT_CREATED`，排除原因後以同一個名稱再呼叫就移開完成 */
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

    /**
     * 在這個測試帳本裡匯入 [content]，並讓每一個鍵都有值、另有兩個問題
     *
     * @param content 要匯入的內容
     * @param source 平台對實際交付的內容計算的 checksum，和寫入之後的內容比對
     */
    private suspend fun MigrationTestLedger.fill(content: TestImport, source: ImportSource) {
        assertEquals(ImportOutcome.COMPLETED, import(content, source))
        state.update(MigrationMetaKey.entries.associateWith { "1" }).valueOrFail()
        assertTrue(
            ledger.addIssues(
                listOf(MigrationFinding("first", "order", "A1", ""), MigrationFinding("second", "order", "A2", "")),
            ),
        )
    }

    /**
     * 確認這個測試帳本的新資料庫沒有任何紀錄與完成時間，只有規定要沿用的鍵與移開之前的全部問題
     *
     * @param issues 移開之前記下的全部問題
     */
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

    /**
     * 以另一個連線開啟這個測試帳本移開後的資料庫，執行 [block] 後關閉
     *
     * @param block 以被移開的資料庫執行的區塊
     */
    private suspend fun MigrationTestLedger.withRetired(block: suspend (RetiredLedger) -> Unit) {
        val retired = RetiredLedger(this, "$root/$targetName")
        assertEquals(OpenDatabaseResult.Opened, retired.handle.openExisting(retired.location))
        block(retired)
        retired.handle.close()
    }

    /**
     * 被移開的資料庫，用另一個連線讀取
     *
     * @param ledger 提供建立連線的方式與時鐘的測試帳本
     * @param directory 被移開後的資料庫目錄，照片在它底下的 `OrderPhotos`
     */
    private class RetiredLedger(ledger: MigrationTestLedger, directory: String) {

        /** 被移開的資料庫與照片的位置 */
        val location = LedgerStorageLocation(directory, "$directory/OrderPhotos")

        /** 讀取被移開的資料庫用的另一個連線 */
        val handle = ledger.makeHandle()

        /** 讀取被移開的資料庫遷移狀態的 [MigrationLedger] */
        private val ledger = makeMigrationLedger(handle, location, ledger.clock)

        /**
         * 被移開的資料庫目前的遷移狀態
         *
         * @return 目前的遷移狀態
         * @throws IllegalStateException 讀不出遷移狀態時
         */
        suspend fun status() = checkNotNull(ledger.status())

        /**
         * 列出被移開的資料庫的照片檔
         *
         * @return 照片目錄裡的檔名，不含暫存目錄
         */
        fun storedPhotoNames() = storedPhotoNames(location)
    }
}
