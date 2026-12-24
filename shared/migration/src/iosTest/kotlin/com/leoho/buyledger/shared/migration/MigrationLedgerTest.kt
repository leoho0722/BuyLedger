package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationMetaKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.test.runTest
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.readByteArray

/** 開啟共用資料庫與讀取遷移狀態的單元測試 */
class MigrationLedgerTest {

    @Test
    fun open_還沒有共用資料庫_不建立任何檔案() = runTest {
        withTestLedger {
            // When
            val result = ledger.open()

            // Then
            assertEquals(OpenLedgerResult.Missing, result)
            assertNull(ledger.status())
            assertFalse(fileExists(root))
        }
    }

    @Test
    fun open_已有共用資料庫_可以讀取狀態() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            handle.close()
            assertNull(ledger.status())

            // When
            val results = List(2) { ledger.open() }

            // Then
            assertEquals(listOf(OpenLedgerResult.Opened, OpenLedgerResult.Opened), results)
            assertEquals(emptyStatus, status())
        }
    }

    @Test
    fun open_檔案不是資料庫_回傳unreadable與診斷代碼() = runTest {
        withTestLedger {
            // Given
            writeFile("${location.databaseDirectory}/BuyLedger-shared.db", "not a database".repeat(100))

            // When
            val result = ledger.open()

            // Then
            assertTrue(assertIs<OpenLedgerResult.Unreadable>(result).diagnosticCode.isNotEmpty())
            assertNull(ledger.status())
        }
    }

    @Test
    fun open_schema版本較新_回傳newerSchema與檔案的版本() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            handle.close()
            overwriteSchemaVersion(99)

            // When
            val result = ledger.open()

            // Then
            assertEquals(OpenLedgerResult.NewerSchema(version = 99), result)
        }
    }

    @Test
    fun status_保存的內容讀不懂_不當作沒有值() = runTest {
        withTestLedger {
            assertNull(makeSession().begin())
            val keys = listOf(
                MigrationMetaKey.IMPORT_COMPLETED_AT,
                MigrationMetaKey.PRIMARY_SWITCHED_AT,
                MigrationMetaKey.LANDED_AT,
            )
            for (key in keys) {
                // Given
                state.update(mapOf(key to "unknown")).valueOrFail()

                // When / Then
                assertNull(ledger.status(), "$key")
                state.update(mapOf(key to "7")).valueOrFail()
            }
            state.update(mapOf(MigrationMetaKey.IMPORT_LAST_OUTCOME to "addedLater")).valueOrFail()
            val expected = emptyStatus.copy(
                importCompletedAtEpochMillis = 7,
                primarySwitchedAtEpochMillis = 7,
                landedAtEpochMillis = 7,
            )
            assertEquals(expected, status())
        }
    }

    @Test
    fun status_影子期公式與落地的紀錄_讀得到每一項() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state.update(
                mapOf(
                    MigrationMetaKey.SHADOW_STARTED_AT to "1",
                    MigrationMetaKey.SHADOW_WRITE_COUNT to "2",
                    MigrationMetaKey.SHADOW_CHECK_COUNT to "3",
                    MigrationMetaKey.SHADOW_MISMATCH_COUNT to "4",
                    MigrationMetaKey.SHADOW_QUEUE_LOST_COUNT to "5",
                    MigrationMetaKey.SHADOW_LAST_CHECK_AT to "6",
                    MigrationMetaKey.SHADOW_LAST_CHECK_RESULT to "queueLost",
                    MigrationMetaKey.SHADOW_REBUILD_PENDING to "",
                    MigrationMetaKey.FORMULA_CHECK_COUNT to "7",
                    MigrationMetaKey.FORMULA_MISMATCH_COUNT to "8",
                    MigrationMetaKey.FORMULA_LAST_CHECK_AT to "9",
                    MigrationMetaKey.LANDING_ATTEMPT_COUNT to "10",
                    MigrationMetaKey.LANDING_BACKUP_NAME to "backup",
                    MigrationMetaKey.ALIGNMENT_COUNT to "11",
                    MigrationMetaKey.ALIGNMENT_LAST_AT to "12",
                    MigrationMetaKey.ALIGNMENT_LAST_RESULT to
                        """{"inserted":13,"updated":14,"removed":15,"backupName":"backup"}""",
                ),
            ).valueOrFail()

            // When
            val status = status()

            // Then
            val expected = emptyStatus.copy(
                shadow = ShadowStatistics(1, 2, 3, 4, 5, 6, ComparisonOutcome.QUEUE_LOST),
                isRebuildPending = true,
                formula = FormulaCheckStatistics(7, 8, 9),
                landing = LandingProgress(10, "backup", stop = null),
                lastAlignment = AlignmentSummary(11, 12, 13, 14, 15, "backup"),
            )
            assertEquals(expected, status)
        }
    }

    @Test
    fun status_影子期公式與落地的紀錄讀不懂_只有那些項目當作沒有() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val keys = listOf(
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
                MigrationMetaKey.LANDING_ATTEMPT_COUNT,
                MigrationMetaKey.ALIGNMENT_COUNT,
                MigrationMetaKey.ALIGNMENT_LAST_AT,
                MigrationMetaKey.ALIGNMENT_LAST_RESULT,
            )
            state.update(keys.associateWith { "unknown" }).valueOrFail()

            // When
            val status = status()

            // Then
            assertEquals(emptyStatus, status)
        }
    }

    @Test
    fun status_失敗次數讀不懂_當成沒有失敗過() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state.update(mapOf(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to "unknown")).valueOrFail()

            // When
            val status = status()

            // Then
            assertEquals(0, status.importConsecutiveFailures)
        }
    }

    @Test
    fun status_切換與寫回的時間不同_各自回傳() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state.update(
                mapOf(MigrationMetaKey.PRIMARY_SWITCHED_AT to "2000", MigrationMetaKey.LANDED_AT to "3000"),
            ).valueOrFail()

            // When
            val status = status()

            // Then
            assertEquals(2_000L to 3_000L, status.primarySwitchedAtEpochMillis to status.landedAtEpochMillis)
        }
    }

    @Test
    fun resetImportFailures_已有失敗次數_歸零並保留最近的結果() = runTest {
        withTestLedger {
            // Given
            val session = makeSession()
            assertNull(session.begin())
            session.abort(ImportAbortReason.EXPORT)
            assertEquals(1, status().importConsecutiveFailures)

            // When
            val isReset = ledger.resetImportFailures()

            // Then
            assertTrue(isReset)
            assertEquals(0, status().importConsecutiveFailures)
            assertEquals(ImportOutcome.EXPORT_FAILED, status().importLastOutcome)
        }
    }

    @Test
    fun addIssues_資料庫沒有開啟_回傳沒有寫入() = runTest {
        withTestLedger {
            // Given
            val findings = listOf(MigrationFinding("code", "", "", ""))

            // When / Then
            assertFalse(ledger.addIssues(findings))
            assertFalse(ledger.resetImportFailures())
            assertNull(makeSession().begin())
            assertTrue(ledger.addIssues(findings))
            assertEquals(listOf("code"), status().issues.map { it.code })
        }
    }

    @Test
    fun cleanUpPhotos_匯入完成之前與之後_只在完成之後清理() = runTest {
        val content = TestImport()
        val source = content.source()
        withTestLedger {
            // Given
            val session = makeSession()
            assertNull(session.begin())
            assertNull(append(session, content))
            assertNull(session.appendPhoto("A1", 2, stagePhoto("unused")))
            storedPhotoNames().forEach { ageFile("${location.photosDirectory}/$it", days = 8) }

            // When
            val isCleanedBeforeImport = ledger.cleanUpPhotos()
            val photosBeforeImport = storedPhotoNames()
            assertEquals(ImportOutcome.COMPLETED, import(content, source))
            val isCleanedAfterImport = ledger.cleanUpPhotos()

            // Then
            assertFalse(isCleanedBeforeImport)
            assertEquals(3, photosBeforeImport.size)
            assertTrue(isCleanedAfterImport)
            assertEquals(2, storedPhotoNames().size)
            assertNotNull(status().importCompletedAtEpochMillis)
        }
    }
}

/** 改寫資料庫檔頭記錄的 schema 版本 (偏移 60 起的 4 個位元組)；資料庫要先關閉 */
private fun MigrationTestLedger.overwriteSchemaVersion(version: Byte) {
    val databasePath = "${location.databaseDirectory}/BuyLedger-shared.db"
    // 關閉時內容已寫回主檔，留下的 `-wal` 會蓋掉改過的檔頭
    for (suffix in listOf("-wal", "-shm")) SystemFileSystem.delete(Path(databasePath + suffix), mustExist = false)
    val content = SystemFileSystem.source(Path(databasePath)).buffered().use { it.readByteArray() }
    content[63] = version
    SystemFileSystem.sink(Path(databasePath)).buffered().use { it.write(content) }
}
