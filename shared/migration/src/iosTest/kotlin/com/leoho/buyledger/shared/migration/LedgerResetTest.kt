@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.toLedgerOrder
import kotlinx.coroutines.test.runTest
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.readByteArray
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 移開共用資料庫的單元測試；清空的規則在 [LegacyImportSessionTest] 驗證 */
class LedgerResetTest {

    /** 移開後的目錄名，測試中固定使用這個名稱 */
    private val targetName = "BuyLedger-shared-retired-20261223T000000Z"

    /** 遷移狀態檔記錄的退役時間，和 [fill] 寫進舊資料庫的不同 */
    private val stateFileRetirement = LegacyStoreRetirement(
        writeBackStoppedAtEpochMillis = 3_000,
        legacyStoreRetiredAtEpochMillis = 3_000,
        legacyDataThroughEpochMillis = 2_000,
    )

    // spectra-scenario: legacy-store-import / Moving the shared database aside
    /** 驗證有資料的帳本移開後整個目錄改名，新的資料庫只沿用規定的狀態與全部問題且沒有紀錄，被移開的資料庫的照片與筆數不變 */
    @Test
    fun moveAside_帳本有資料_移開整個目錄並只帶走規定的狀態() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)
            val photoNames = storedPhotoNames()
            val issues = status().issues

            // When
            val result = reset.moveAside(targetName, retirement = null)

            // Then
            assertEquals(MoveAsideResult.MOVED, result)
            assertMoved(issues)
            assertEquals(emptySet(), storedPhotoNames())

            // 既有的 repository 寫進新的資料庫，被移開的那一份不變
            orders.createOrder(OrderInput(makeRawOrder("N1").toLedgerOrder().valueOrFail(), emptyList())).valueOrFail()
            assertEquals(listOf("N1"), orders.fetchOrders().valueOrFail().map { it.id })
            withMovedAsideLedger { movedAside ->
                assertEquals(photoNames, movedAside.storedPhotoNames())
                assertEquals(content.counts, movedAside.status().recordCounts)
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
                if (completedSteps >= 3) {
                    assertEquals(MoveAsideResult.MOVED, reset.moveAside(targetName, retirement = null))
                }
                handle.close()

                // When
                val result = reset.moveAside(targetName, retirement = null)

                // Then
                assertEquals(MoveAsideResult.MOVED, result)
                assertMoved(issues)
                withMovedAsideLedger { assertEquals(content.counts, it.status().recordCounts) }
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
            val results = List(2) { reset.moveAside(targetName, retirement = null) }

            // Then
            assertEquals(listOf(MoveAsideResult.MOVED, MoveAsideResult.MOVED), results)
            val issue = status().issues.single()
            assertEquals("migrationMetaLost" to targetName, issue.code to issue.reference)
            assertEquals("not a database".repeat(100), readFile("$root/$targetName/BuyLedger-shared.db"))
        }
    }

    /** 驗證讀不出舊資料庫的狀態時，新的資料庫同時記下遺失的狀態與狀態檔的退役時間，再呼叫一次的結果相同 */
    @Test
    fun moveAside_資料庫打不開而平台資料庫已退役_新的資料庫記下退役的時間() = runTest {
        withTestLedger {
            // Given
            writeFile("${location.databaseDirectory}/BuyLedger-shared.db", "not a database".repeat(100))
            assertIs<OpenLedgerResult.Unreadable>(ledger.open())

            // When
            val results = List(2) { reset.moveAside(targetName, stateFileRetirement) }

            // Then
            assertEquals(listOf(MoveAsideResult.MOVED, MoveAsideResult.MOVED), results)
            assertEquals(stateFileRetirement, status().retirement)
            assertEquals(listOf("migrationMetaLost"), status().issues.map { it.code })
        }
    }

    /** 驗證沒有舊資料庫時，新的資料庫記下狀態檔的退役時間，不記問題 */
    @Test
    fun moveAside_還沒有資料庫而平台資料庫已退役_新的資料庫記下退役的時間() = runTest {
        withTestLedger {
            // Given
            // 資料庫的上層目錄要先存在，和裝過 App 的裝置相同
            writeFile("$root/other", "")

            // When
            val result = reset.moveAside(targetName, stateFileRetirement)

            // Then
            assertEquals(MoveAsideResult.MOVED, result)
            assertEquals(stateFileRetirement, status().retirement)
            assertEquals(emptyList(), status().issues)
        }
    }

    /** 驗證舊資料庫與狀態檔都記錄了退役時間時，新的資料庫採用狀態檔的，再呼叫一次的結果相同 */
    @Test
    fun moveAside_舊資料庫與狀態檔都有退役時間_以狀態檔為準() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)
            val recordedRetirement = status().retirement

            // When
            val results = List(2) { reset.moveAside(targetName, stateFileRetirement) }

            // Then
            assertEquals(listOf(MoveAsideResult.MOVED, MoveAsideResult.MOVED), results)
            assertEquals(LegacyStoreRetirement(1, 1, 1), recordedRetirement)
            assertEquals(stateFileRetirement, status().retirement)
        }
    }

    /** 驗證只有狀態檔記錄了退役時間時，新的資料庫採用狀態檔的，並照樣帶走舊資料庫的問題 */
    @Test
    fun moveAside_讀得出舊資料庫但沒有退役時間_採用狀態檔的時間() = runTest {
        withTestLedger {
            // Given
            assertTrue(ledger.openOrCreate())
            assertTrue(ledger.addIssues(listOf(MigrationFinding("first", "order", "A1", ""))))
            val recordedRetirement = status().retirement

            // When
            val result = reset.moveAside(targetName, stateFileRetirement)

            // Then
            assertEquals(MoveAsideResult.MOVED, result)
            assertNull(recordedRetirement)
            assertEquals(stateFileRetirement, status().retirement)
            assertEquals(listOf("first"), status().issues.map { it.code })
        }
    }

    /** 驗證狀態檔沒有記錄退役時間時，新的資料庫沿用舊資料庫的 */
    @Test
    fun moveAside_狀態檔沒有退役時間_沿用舊資料庫的時間() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)

            // When
            val result = reset.moveAside(targetName, retirement = null)

            // Then
            assertEquals(MoveAsideResult.MOVED, result)
            assertEquals(LegacyStoreRetirement(1, 1, 1), status().retirement)
        }
    }

    /** 驗證還沒有資料庫時移開回傳 `MOVED`，只建立空的資料庫，而且不產生改名後的目錄 */
    @Test
    fun moveAside_還沒有資料庫_建立空的資料庫() = runTest {
        withTestLedger {
            // When
            writeFile("$root/other", "")
            val result = reset.moveAside(targetName, retirement = null)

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
                val result = reset.moveAside(name, retirement = null)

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
            val result = separatedReset.moveAside(targetName, retirement = null)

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
            val blocked = reset.moveAside(targetName, retirement = null)
            deleteFile(location.databaseDirectory)
            val resumed = reset.moveAside(targetName, retirement = null)

            // Then
            assertEquals(MoveAsideResult.DATABASE_NOT_CREATED, blocked)
            assertEquals(MoveAsideResult.MOVED, resumed)
            assertMoved(issues)
        }
    }

    // spectra-scenario: legacy-store-import / Moving aside without opening the old database
    /** 驗證舊資料庫有紀錄與 30 次比對時不開啟舊檔就移開，新的資料庫沒有任何紀錄與統計，只記下遺失的狀態 */
    @Test
    fun moveAsideWithoutOpening_舊檔有紀錄與統計_新的資料庫只記遺失的狀態() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)
            state.update(mapOf(MigrationMetaKey.SHADOW_CHECK_COUNT to "30")).valueOrFail()
            handle.close()
            val before = directoryContents(Path(location.databaseDirectory))
            var detachedHandleCount = 0
            val countingReset = makeLedgerReset(handle, location, clock) {
                detachedHandleCount += 1
                makeHandle()
            }

            // When
            val result = countingReset.moveAsideWithoutOpening(targetName, retirement = null)

            // Then
            assertEquals(MoveAsideResult.MOVED, result)
            assertEquals(0, detachedHandleCount)
            assertEquals(before, directoryContents(Path("$root/$targetName")))
            assertOnlyLostState()
            assertNull(state.value(MigrationMetaKey.SHADOW_CHECK_COUNT).valueOrFail())
        }
    }

    /** 驗證舊檔毀損時不開啟舊檔就移開，舊檔內容不變，新的資料庫可以寫入與讀取，而且記有問題 */
    @Test
    fun moveAsideWithoutOpening_舊檔毀損_舊檔不變而且新的資料庫可以使用() = runTest {
        withTestLedger {
            // Given
            writeFile("${location.databaseDirectory}/BuyLedger-shared.db", "not a database".repeat(100))
            assertIs<OpenLedgerResult.Unreadable>(ledger.open())

            // When / Then
            assertMovesWithoutOpening()
        }
    }

    /** 驗證舊檔會讓開啟失敗 (格式版本比程式新) 時不開啟舊檔就移開，舊檔內容不變，新的資料庫可以使用 */
    @Test
    fun moveAsideWithoutOpening_舊檔會讓開啟失敗_舊檔不變而且新的資料庫可以使用() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)
            handle.close()
            overwriteSchemaVersion(99)
            assertIs<OpenLedgerResult.NewerSchema>(ledger.open())

            // When / Then
            assertMovesWithoutOpening()
        }
    }

    /** 驗證改名失敗時回傳 `DIRECTORY_NOT_MOVED`，不建立新的資料庫也不開啟舊檔，之後以可用的名稱可以移開 */
    @Test
    fun moveAsideWithoutOpening_改名失敗_不建立新的資料庫() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)
            handle.close()
            val before = directoryContents(Path(root))

            // When
            // 超過檔案系統的名稱長度上限，改名一定失敗
            val result = reset.moveAsideWithoutOpening("x".repeat(300), retirement = null)

            // Then
            assertEquals(MoveAsideResult.DIRECTORY_NOT_MOVED, result)
            assertEquals(before, directoryContents(Path(root)))
            assertNull(ledger.status())
            assertEquals(MoveAsideResult.MOVED, reset.moveAsideWithoutOpening(targetName, retirement = null))
            assertOnlyLostState()
        }
    }

    // spectra-scenario: legacy-store-import / Moving aside without opening is interrupted
    /** 驗證改名、建立新的資料庫或整個移開之後中斷，再以同一個名稱呼叫一次，結果和一次做完相同而且舊檔不變 */
    @Test
    fun moveAsideWithoutOpening_每一步之後中斷_再呼叫一次得到相同的結果() = runTest {
        val content = TestImport()
        val source = content.source()
        for (completedSteps in 1..3) {
            withTestLedger {
                // Given
                fill(content, source)
                handle.close()
                val before = directoryContents(Path(location.databaseDirectory))
                handle.moveDirectory(location, "$root/$targetName").valueOrFail()
                if (completedSteps >= 2) assertEquals(CreateDatabaseResult.Created, handle.create(location))
                if (completedSteps >= 3) {
                    assertEquals(MoveAsideResult.MOVED, reset.moveAsideWithoutOpening(targetName, retirement = null))
                }
                handle.close()

                // When
                val result = reset.moveAsideWithoutOpening(targetName, retirement = null)

                // Then
                assertEquals(MoveAsideResult.MOVED, result, "$completedSteps")
                assertOnlyLostState()
                assertEquals(before, directoryContents(Path("$root/$targetName")), "$completedSteps")
                assertEquals(
                    setOf("BuyLedger-shared", targetName),
                    SystemFileSystem.list(Path(root)).map { it.name }.toSet(),
                    "$completedSteps",
                )
            }
        }
    }

    // spectra-scenario: primary-store-switch / Moving aside after repeated interruptions
    /** 驗證帶著狀態檔的退役時間移開時寫進新的資料庫，重做一次的結果相同，完成標記不沿用 */
    @Test
    fun moveAsideWithoutOpening_平台資料庫已退役_新的資料庫記下退役的時間() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            fill(content, source)
            handle.close()

            // When
            val results = List(2) { reset.moveAsideWithoutOpening(targetName, stateFileRetirement) }

            // Then
            assertEquals(listOf(MoveAsideResult.MOVED, MoveAsideResult.MOVED), results)
            assertEquals(stateFileRetirement, status().retirement)
            assertEquals(
                setOf(
                    MigrationMetaKey.WRITE_BACK_STOPPED_AT,
                    MigrationMetaKey.LEGACY_STORE_RETIRED_AT,
                    MigrationMetaKey.LEGACY_DATA_THROUGH,
                ),
                state.values().valueOrFail().keys,
            )
            assertEquals(listOf("migrationMetaLost"), status().issues.map { it.code })
        }
    }

    /** 驗證還沒有資料庫時不開啟舊檔的移開只建立空的資料庫，不記問題 */
    @Test
    fun moveAsideWithoutOpening_還沒有資料庫_不記問題() = runTest {
        withTestLedger {
            // Given
            // 資料庫的上層目錄要先存在，和裝過 App 的裝置相同
            writeFile("$root/other", "")

            // When
            val result = reset.moveAsideWithoutOpening(targetName, retirement = null)

            // Then
            assertEquals(MoveAsideResult.MOVED, result)
            assertEquals(emptyList(), status().issues)
            assertFalse(fileExists("$root/$targetName"))
        }
    }

    /**
     * 確認不開啟舊檔的移開把目前的資料庫目錄原封不動改名，新的資料庫可以寫入與讀取，而且只記下遺失的狀態
     */
    private suspend fun MigrationTestLedger.assertMovesWithoutOpening() {
        // 開啟失敗的檢查可能留下檔案，內容在這之後才記下
        val before = directoryContents(Path(location.databaseDirectory))
        var detachedHandleCount = 0
        val countingReset = makeLedgerReset(handle, location, clock) {
            detachedHandleCount += 1
            makeHandle()
        }

        val result = countingReset.moveAsideWithoutOpening(targetName, retirement = null)

        assertEquals(MoveAsideResult.MOVED, result)
        assertEquals(0, detachedHandleCount)
        assertEquals(before, directoryContents(Path("$root/$targetName")))
        assertOnlyLostState()
        orders.createOrder(OrderInput(makeRawOrder("N1").toLedgerOrder().valueOrFail(), emptyList())).valueOrFail()
        assertEquals(listOf("N1"), orders.fetchOrders().valueOrFail().map { it.id })
    }

    /** 確認新的資料庫沒有任何紀錄與遷移紀錄，問題只有一筆遺失的狀態，指向移開後的目錄 */
    private suspend fun MigrationTestLedger.assertOnlyLostState() {
        assertEquals(emptySet(), state.values().valueOrFail().keys)
        assertEquals(emptyCounts, status().recordCounts)
        val issue = status().issues.single()
        assertEquals("migrationMetaLost" to targetName, issue.code to issue.reference)
    }

    /**
     * 讀出 [directory] 底下所有檔案的內容
     *
     * @param directory 要讀的目錄
     * @param prefix 檔名前面加上的相對路徑
     * @return 相對路徑對應檔案內容；空目錄不列入
     */
    private fun directoryContents(directory: Path, prefix: String = ""): Map<String, List<Byte>> =
        SystemFileSystem.list(directory).fold(emptyMap<String, List<Byte>>()) { contents, entry ->
            val name = prefix + entry.name
            if (SystemFileSystem.metadataOrNull(entry)?.isDirectory == true) {
                contents + directoryContents(entry, "$name/")
            } else {
                contents + (
                    name to SystemFileSystem
                        .source(entry)
                        .buffered()
                        .use { it.readByteArray() }
                        .toList()
                    )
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
                MigrationMetaKey.WRITE_BACK_STOPPED_AT,
                MigrationMetaKey.LEGACY_STORE_RETIRED_AT,
                MigrationMetaKey.LEGACY_DATA_THROUGH,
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
    private suspend fun MigrationTestLedger.withMovedAsideLedger(block: suspend (MovedAsideLedger) -> Unit) {
        val movedAside = MovedAsideLedger(this, "$root/$targetName")
        assertEquals(OpenDatabaseResult.Opened, movedAside.handle.openExisting(movedAside.location))
        block(movedAside)
        movedAside.handle.close()
    }

    /**
     * 被移開的資料庫，用另一個連線讀取
     *
     * @param testLedger 提供建立連線的方式與時鐘的測試帳本
     * @param directory 被移開後的資料庫目錄，照片在它底下的 `OrderPhotos`
     */
    private class MovedAsideLedger(testLedger: MigrationTestLedger, directory: String) {

        /** 被移開的資料庫與照片的位置 */
        val location = LedgerStorageLocation(directory, "$directory/OrderPhotos")

        /** 讀取被移開的資料庫用的另一個連線 */
        val handle = testLedger.makeHandle()

        /** 讀取被移開的資料庫遷移狀態的 [MigrationLedger] */
        private val ledger = makeMigrationLedger(handle, location, testLedger.clock)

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
