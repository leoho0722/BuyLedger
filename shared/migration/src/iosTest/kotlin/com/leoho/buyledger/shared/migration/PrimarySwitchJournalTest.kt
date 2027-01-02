package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationMetaKey
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 改變主要來源的紀錄的單元測試 */
class PrimarySwitchJournalTest {

    /** 測試用的一個問題，訂單 A1 的 `chargedAmount` 不同 */
    private val finding = MigrationFinding("shadowMismatch", "order", "A1", "chargedAmount")

    /** 測試用的退役紀錄 */
    private val retirement = LegacyStoreRetirement(
        writeBackStoppedAtEpochMillis = 3_000,
        legacyStoreRetiredAtEpochMillis = 3_001,
        legacyDataThroughEpochMillis = 2_500,
    )

    /** 驗證每一種比對結果都記下時間、代碼與差異，而且只有需要重建的結果才標記待重建 */
    @Test
    fun recordComparison_各種結果_記下結果與差異並只在資料不同時標記待重建() = runTest {
        val cases = listOf(
            Triple(ComparisonOutcome.MATCHED, "matched", false),
            Triple(ComparisonOutcome.RESULT_MISMATCHED, "resultMismatched", false),
            Triple(ComparisonOutcome.MISMATCHED, "mismatched", true),
            Triple(ComparisonOutcome.LEGACY_STORE_EMPTY, "legacyStoreEmpty", false),
        )
        assertEquals(ComparisonOutcome.entries, cases.map { it.first })
        for ((outcome, storedResult, isRebuildPending) in cases) {
            withTestLedger {
                // Given
                assertNull(makeSession().begin())
                val journal = makePrimarySwitchJournal(handle, clock)

                // When
                val isRecorded = journal.recordComparison(outcome, listOf(finding))

                // Then
                assertTrue(isRecorded)
                val values = state.values().valueOrFail()
                assertEquals(storedResult, values[MigrationMetaKey.SHADOW_LAST_CHECK_RESULT])
                assertEquals("${now.toEpochMilliseconds()}", values[MigrationMetaKey.SHADOW_LAST_CHECK_AT])
                assertEquals(isRebuildPending, status().isRebuildPending, storedResult)
                assertEquals(listOf("A1"), status().issues.map { it.reference }, storedResult)
            }
        }
    }

    /** 驗證待重建的標記記的是匯入完成時間，重新匯入改了完成時間之後標記視為過時 */
    @Test
    fun recordComparison_標記待重建之後重新匯入_標記視為過時() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state.update(mapOf(MigrationMetaKey.IMPORT_COMPLETED_AT to "100")).valueOrFail()
            val journal = makePrimarySwitchJournal(handle, clock)
            assertTrue(journal.recordComparison(ComparisonOutcome.MISMATCHED, emptyList()))
            assertTrue(journal.recordComparison(ComparisonOutcome.MATCHED, emptyList()))
            val isPendingBeforeImport = status().isRebuildPending

            // When
            // 不認得標記的舊版清空帳本後重新匯入，只會改寫匯入完成的時間
            state.update(mapOf(MigrationMetaKey.IMPORT_COMPLETED_AT to "200")).valueOrFail()

            // Then
            assertTrue(isPendingBeforeImport)
            assertFalse(status().isRebuildPending)
        }
    }

    /** 驗證切換與退役一起記下，並清除之前的版本沒有完成的寫回與全部統計，匯入的紀錄保留 */
    @Test
    fun recordSwitch_留有之前版本的紀錄_記下切換與退役並清除統計() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state.update(MigrationMetaKey.entries.associateWith { "1" }).valueOrFail()
            val journal = makePrimarySwitchJournal(handle, clock)

            // When
            val isRecorded = journal.recordSwitch(2_000, "new", retirement, listOf(finding))

            // Then
            assertTrue(isRecorded)
            val expected = mapOf(
                MigrationMetaKey.IMPORT_COMPLETED_AT to "1",
                MigrationMetaKey.LEGACY_STORE_ABSENT to "1",
                MigrationMetaKey.STARTED_EMPTY_AT to "1",
                MigrationMetaKey.IMPORT_SOURCE_CHECKSUM to "1",
                MigrationMetaKey.IMPORT_APP_VERSION to "1",
                MigrationMetaKey.IMPORT_ENTITY_COUNTS to "1",
                MigrationMetaKey.IMPORT_LAST_OUTCOME to "1",
                MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to "1",
                MigrationMetaKey.PRIMARY_SWITCHED_AT to "2000",
                MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM to "new",
                MigrationMetaKey.LANDED_AT to "1",
                MigrationMetaKey.WRITE_BACK_STOPPED_AT to "3000",
                MigrationMetaKey.LEGACY_STORE_RETIRED_AT to "3001",
                MigrationMetaKey.LEGACY_DATA_THROUGH to "2500",
                MigrationMetaKey.SHADOW_REBUILD_PENDING to "1",
            )
            assertEquals(expected, state.values().valueOrFail())
            assertEquals(retirement, status().retirement)
            assertEquals(listOf("A1"), status().issues.map { it.reference })
        }
    }

    // spectra-scenario: primary-store-switch / Interrupted between the two records
    /** 驗證補寫時不知道 checksum，不留下上一次切換的 checksum */
    @Test
    fun recordSwitch_補寫較新的時間_不留下舊的checksum() = runTest {
        withTestLedger {
            // Given
            markImported()
            val journal = makePrimarySwitchJournal(handle, clock)
            journal.recordSwitch(1_000, checksum = "old", retirement = null, findings = emptyList())

            // When
            val isRecorded = journal.recordSwitch(2_000, checksum = null, retirement, findings = emptyList())

            // Then
            assertTrue(isRecorded)
            assertEquals(2_000L, status().primarySwitchedAtEpochMillis)
            assertNull(state.value(MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM).valueOrFail())
        }
    }

    /** 驗證同一次切換重做時保留切換的時間與 checksum，只清除沒有完成的寫回並補上退役 */
    @Test
    fun recordSwitch_時間相同_保留切換並補上退役() = runTest {
        withTestLedger {
            // Given
            markImported()
            val journal = makePrimarySwitchJournal(handle, clock)
            journal.recordSwitch(2_000, checksum = "checksum", retirement = null, findings = emptyList())
            state
                .update(
                    mapOf(
                        MigrationMetaKey.LANDING_ATTEMPT_COUNT to "1",
                        MigrationMetaKey.LANDING_BACKUP_NAME to "landing-1",
                    ),
                ).valueOrFail()

            // When
            val results = List(2) {
                journal.recordSwitch(2_000, checksum = null, retirement, findings = listOf(finding))
            }

            // Then
            assertEquals(listOf(true, true), results)
            val status = status()
            assertNull(status.unfinishedLanding)
            assertEquals(2_000L, status.primarySwitchedAtEpochMillis)
            assertEquals("checksum", state.value(MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM).valueOrFail())
            assertEquals(retirement, status.retirement)
            assertEquals(1, status.issues.size)
        }
    }

    /** 驗證沒有交付退役紀錄時，原本的退役與統計都不變 */
    @Test
    fun recordSwitch_沒有退役紀錄_不改原本的退役與統計() = runTest {
        withTestLedger {
            // Given
            markImported()
            val journal = makePrimarySwitchJournal(handle, clock)
            journal.recordSwitch(1_000, checksum = null, retirement, findings = emptyList())
            journal.recordComparison(ComparisonOutcome.MATCHED, emptyList())

            // When
            val isRecorded = journal.recordSwitch(2_000, checksum = null, retirement = null, findings = emptyList())

            // Then
            assertTrue(isRecorded)
            assertEquals(retirement, status().retirement)
            assertEquals("matched", state.value(MigrationMetaKey.SHADOW_LAST_CHECK_RESULT).valueOrFail())
        }
    }

    /** 驗證新安裝與以空白帳本開始的資料庫沒有匯入過，也能記成主要來源 */
    @Test
    fun recordSwitch_只有其他完成標記_記下切換() = runTest {
        val markers = listOf(MigrationMetaKey.LEGACY_STORE_ABSENT, MigrationMetaKey.STARTED_EMPTY_AT)
        for (marker in markers) {
            withTestLedger {
                // Given
                assertNull(makeSession().begin())
                state.update(mapOf(marker to "100")).valueOrFail()
                val journal = makePrimarySwitchJournal(handle, clock)

                // When
                val isRecorded = journal.recordSwitch(2_000, checksum = null, retirement = null, emptyList())

                // Then
                assertTrue(isRecorded, marker.name)
                assertEquals(2_000L, status().primarySwitchedAtEpochMillis, marker.name)
                assertNull(status().retirement, marker.name)
            }
        }
    }

    /** 驗證沒有任何完成標記的資料庫不會被記成主要來源，也不記下退役與問題 */
    @Test
    fun recordSwitch_沒有完成標記_不寫入() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makePrimarySwitchJournal(handle, clock)

            // When
            val isRecorded = journal.recordSwitch(2_000, "checksum", retirement, listOf(finding))

            // Then
            assertFalse(isRecorded)
            assertEquals(emptyStatus, status())
        }
    }

    /** 驗證改回以平台資料庫為主時記下時間並清除沒有完成的寫回，切換與退役的時間保留 */
    @Test
    fun recordLanding_留有沒有完成的寫回_記下時間並清除() = runTest {
        withTestLedger {
            // Given
            markImported()
            val journal = makePrimarySwitchJournal(handle, clock)
            journal.recordSwitch(2_000, checksum = null, retirement, findings = emptyList())
            state.update(mapOf(MigrationMetaKey.LANDING_BACKUP_NAME to "landing-1")).valueOrFail()

            // When
            val isRecorded = journal.recordLanding(landedAtEpochMillis = 5_000)

            // Then
            assertTrue(isRecorded)
            val status = status()
            assertNull(status.unfinishedLanding)
            assertEquals(2_000L, status.primarySwitchedAtEpochMillis)
            assertEquals(5_000L, status.landedAtEpochMillis)
            assertEquals(retirement, status.retirement)
        }
    }

    /** 驗證資料庫沒有開啟時每個操作都說得出沒有寫入 */
    @Test
    fun 全部操作_資料庫沒有開啟_回報沒有寫入() = runTest {
        withTestLedger {
            // Given
            val journal = makePrimarySwitchJournal(handle, clock)

            // When
            val results = listOf(
                journal.recordComparison(ComparisonOutcome.MATCHED, listOf(finding)),
                journal.recordSwitch(1, checksum = null, retirement, listOf(finding)),
                journal.recordLanding(landedAtEpochMillis = 5_000),
            )

            // Then
            assertEquals(listOf(false, false, false), results)
        }
    }

    /** 開啟資料庫並寫入匯入完成的標記 */
    private suspend fun MigrationTestLedger.markImported() {
        assertNull(makeSession().begin())
        state.update(mapOf(MigrationMetaKey.IMPORT_COMPLETED_AT to "100")).valueOrFail()
    }
}
