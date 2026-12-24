package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationMetaKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.test.runTest

/** 落地與對齊紀錄的單元測試 */
class LandingJournalTest {

    @Test
    fun recordAttempt_第二次開始_沿用第一次的備份名稱且切換時間不往回寫() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeLandingJournal(handle, clock)

            // When
            val first = journal.recordAttempt("backup-1", switchedAtEpochMillis = 2_000)
            val second = journal.recordAttempt("backup-2", switchedAtEpochMillis = 1_000)

            // Then
            assertEquals(LandingAttempt(1, "backup-1"), first)
            assertEquals(LandingAttempt(2, "backup-1"), second)
            val status = status()
            assertEquals(LandingProgress(2, "backup-1"), status.landing)
            assertEquals(2_000L, status.primarySwitchedAtEpochMillis)
        }
    }

    @Test
    fun recordAttempt_記錄的切換時間較舊_補寫成傳入的時間() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            state.update(mapOf(MigrationMetaKey.PRIMARY_SWITCHED_AT to "1000")).valueOrFail()
            val journal = makeLandingJournal(handle, clock)

            // When
            val attempt = journal.recordAttempt("backup-1", switchedAtEpochMillis = 3_000)

            // Then
            assertEquals(LandingAttempt(1, "backup-1"), attempt)
            assertEquals(3_000L, status().primarySwitchedAtEpochMillis)
        }
    }

    @Test
    fun finish_落地開始之後_記下時間並清掉次數與備份名稱() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeLandingJournal(handle, clock)
            journal.recordAttempt("backup-1", switchedAtEpochMillis = 2_000)

            // When
            val isFinished = journal.finish(landedAtEpochMillis = 5_000)

            // Then
            assertTrue(isFinished)
            val status = status()
            assertEquals(LandingProgress(0, null), status.landing)
            assertEquals(2_000L, status.primarySwitchedAtEpochMillis)
            assertEquals(5_000L, status.landedAtEpochMillis)
            assertNull(state.value(MigrationMetaKey.LANDING_ATTEMPT_COUNT).valueOrFail())
            assertNull(state.value(MigrationMetaKey.LANDING_BACKUP_NAME).valueOrFail())
        }
    }

    @Test
    fun recordAlignment_完成兩次_次數累加並保留最後一次的內容() = runTest {
        // 名稱裡的引號與反斜線要能原樣讀回
        val backupName = """backup "2" \ final"""
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeLandingJournal(handle, clock)

            // When
            val results = listOf(
                journal.recordAlignment(9, 9, 9, "backup-1"),
                journal.recordAlignment(1, 2, 3, backupName),
            )

            // Then
            assertEquals(listOf(true, true), results)
            val expected = AlignmentSummary(2, now.toEpochMilliseconds(), 1, 2, 3, backupName)
            assertEquals(expected, status().lastAlignment)
        }
    }

    @Test
    fun recordRemovals_刪除之前_每一筆都記成問題() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeLandingJournal(handle, clock)
            val findings = listOf(
                MigrationFinding("alignmentRemoval", "order", "A1", ""),
                MigrationFinding("alignmentRemoval", "order", "A2", ""),
            )

            // When
            val isRecorded = journal.recordRemovals(findings)

            // Then
            assertTrue(isRecorded)
            assertEquals(listOf("A1", "A2"), status().issues.map { it.reference })
        }
    }

    @Test
    fun record_資料庫沒有開啟_回傳沒有寫入() = runTest {
        withTestLedger {
            // Given
            val journal = makeLandingJournal(handle, clock)

            // When
            val attempt = journal.recordAttempt("backup-1", switchedAtEpochMillis = 2_000)
            val results = listOf(
                journal.recordRemovals(listOf(MigrationFinding("alignmentRemoval", "order", "A1", ""))),
                journal.recordAlignment(1, 2, 3, "backup-1"),
                journal.finish(landedAtEpochMillis = 5_000),
            )

            // Then
            assertNull(attempt)
            assertEquals(listOf(false, false, false), results)
        }
    }
}
