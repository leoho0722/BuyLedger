package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationMetaKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.test.runTest

/** 開啟共用資料庫與讀取遷移狀態的單元測試 */
class MigrationLedgerTest {

    @Test
    fun open_還沒有共用資料庫_不建立任何檔案() = runTest {
        withTestLedger {
            // When
            val result = ledger.open()

            // Then
            assertEquals(OpenLedgerResult.MISSING, result)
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
            assertEquals(listOf(OpenLedgerResult.OPENED, OpenLedgerResult.OPENED), results)
            assertEquals(MigrationLedgerStatus(null, null, 0, null, null, emptyCounts, emptyList()), status())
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
            assertEquals(MigrationLedgerStatus(7, null, 0, 7, 7, emptyCounts, emptyList()), status())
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
