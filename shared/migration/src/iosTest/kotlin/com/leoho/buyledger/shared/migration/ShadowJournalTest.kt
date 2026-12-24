package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationMetaKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlin.time.Instant
import kotlinx.coroutines.test.runTest

/** 影子期紀錄的單元測試 */
class ShadowJournalTest {

    /** 測試用的一個問題，訂單 A1 的 `chargedAmount` 不同 */
    private val finding = MigrationFinding("shadowMismatch", "order", "A1", "chargedAmount")

    /** 驗證每一種比對結果只加對應的次數，而且只有需要重建的結果才標記待重建 */
    @Test
    fun recordComparison_各種結果_只加對應的次數與待重建標記() = runTest {
        val cases = listOf(
            ComparisonCase(ComparisonOutcome.MATCHED, "matched", 0, 0, isRebuildPending = false),
            ComparisonCase(ComparisonOutcome.RESULT_MISMATCHED, "resultMismatched", 1, 0, isRebuildPending = false),
            ComparisonCase(ComparisonOutcome.MISMATCHED, "mismatched", 1, 0, isRebuildPending = true),
            ComparisonCase(ComparisonOutcome.QUEUE_LOST, "queueLost", 0, 1, isRebuildPending = true),
            ComparisonCase(ComparisonOutcome.LEGACY_STORE_EMPTY, "legacyStoreEmpty", 0, 0, isRebuildPending = false),
        )
        assertEquals(ComparisonOutcome.entries, cases.map { it.outcome })
        for (case in cases) {
            withTestLedger {
                // Given
                assertNull(makeSession().begin())
                val journal = makeShadowJournal(handle, clock)

                // When
                val isRecorded = journal.recordComparison(case.outcome, listOf(finding))

                // Then
                assertTrue(isRecorded)
                val status = status()
                val expected = ShadowStatistics(
                    startedAtEpochMillis = null,
                    writeCount = 0,
                    checkCount = 1,
                    mismatchCount = case.mismatchCount,
                    queueLostCount = case.queueLostCount,
                    lastCheckAtEpochMillis = now.toEpochMilliseconds(),
                    lastCheckOutcome = case.outcome,
                )
                assertEquals(expected, status.shadow, case.storedResult)
                assertEquals(case.isRebuildPending, status.isRebuildPending, case.storedResult)
                assertEquals(FormulaCheckStatistics(0, 0, null), status.formula, case.storedResult)
                assertEquals(listOf("A1"), status.issues.map { it.reference }, case.storedResult)
                val storedResult = state.value(MigrationMetaKey.SHADOW_LAST_CHECK_RESULT).valueOrFail()
                assertEquals(case.storedResult, storedResult)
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
            val journal = makeShadowJournal(handle, clock)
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

    /** 驗證同樣的寫入問題記錄兩次時寫入次數是 2，問題只有一筆 */
    @Test
    fun recordWrite_同樣的問題記兩次_次數是2而問題只有一筆() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeShadowJournal(handle, clock)

            // When
            val results = List(2) { journal.recordWrite(finding) }

            // Then
            assertEquals(listOf(true, true), results)
            val status = status()
            assertEquals(ShadowStatistics(null, 2, 0, 0, 0, null, null), status.shadow)
            assertEquals(listOf("A1"), status.issues.map { it.reference })
        }
    }

    /** 驗證寫入結果相同 (沒有問題) 時只加寫入次數，不記錄問題也不標記待重建 */
    @Test
    fun recordWrite_結果相同_只加寫入次數() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeShadowJournal(handle, clock)

            // When
            val isRecorded = journal.recordWrite(finding = null)

            // Then
            assertTrue(isRecorded)
            val status = status()
            assertEquals(ShadowStatistics(null, 1, 0, 0, 0, null, null), status.shadow)
            assertEquals(emptyList(), status.issues)
            assertFalse(status.isRebuildPending)
        }
    }

    /** 驗證影子期開始的時間只在第一次記下，之後呼叫不改寫 */
    @Test
    fun recordStart_第二次呼叫_不改第一次的時間() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            var currentMillis = 1_000L
            val movingClock = object : Clock {
                override fun now() = Instant.fromEpochMilliseconds(currentMillis)
            }
            val journal = makeShadowJournal(handle, movingClock)

            // When
            val first = journal.recordStart()
            currentMillis = 2_000
            val second = journal.recordStart()

            // Then
            assertTrue(first && second)
            assertEquals(ShadowStatistics(1_000, 0, 0, 0, 0, null, null), status().shadow)
        }
    }

    /** 驗證公式對照每次都加對照次數，有不同時不符次數只加一次，每一項差異都記錄 */
    @Test
    fun recordFormulaCheck_相同與不同各一次_不符次數只加一次() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeShadowJournal(handle, clock)

            // When
            val results = listOf(
                journal.recordFormulaCheck(emptyList()),
                journal.recordFormulaCheck(listOf(finding, finding.copy(reference = "A2"))),
            )

            // Then
            assertEquals(listOf(true, true), results)
            val status = status()
            assertEquals(FormulaCheckStatistics(2, 1, now.toEpochMilliseconds()), status.formula)
            assertEquals(ShadowStatistics(null, 0, 0, 0, 0, null, null), status.shadow)
            assertEquals(listOf("A1", "A2"), status.issues.map { it.reference })
        }
    }

    /** 驗證資料庫沒有開啟時影子期的四種紀錄都回傳 `false` 而沒有寫入 */
    @Test
    fun record_資料庫沒有開啟_回傳沒有寫入() = runTest {
        withTestLedger {
            // Given
            val journal = makeShadowJournal(handle, clock)

            // When
            val results = listOf(
                journal.recordStart(),
                journal.recordWrite(finding),
                journal.recordComparison(ComparisonOutcome.MISMATCHED, listOf(finding)),
                journal.recordFormulaCheck(listOf(finding)),
            )

            // Then
            assertEquals(listOf(false, false, false, false), results)
        }
    }

    /**
     * 一種比對結果與預期的次數
     *
     * @property outcome 比對的結果
     * @property storedResult 寫進遷移狀態的代碼
     * @property mismatchCount 不符的次數
     * @property queueLostCount 有寫入沒有重做到的次數
     * @property isRebuildPending 是否標記為待重建
     */
    private data class ComparisonCase(
        val outcome: ComparisonOutcome,
        val storedResult: String,
        val mismatchCount: Int,
        val queueLostCount: Int,
        val isRebuildPending: Boolean,
    )
}
