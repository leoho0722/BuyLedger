package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationMetaKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.test.runTest

/** 落地與對齊紀錄的單元測試 */
class LandingJournalTest {

    /** 驗證第二次開始落地時次數加一，沿用第一次的備份名稱，切換時間不往回寫 */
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
            assertEquals(LandingProgress(2, "backup-1", stop = null), status.landing)
            assertEquals(2_000L, status.primarySwitchedAtEpochMillis)
        }
    }

    /** 驗證記錄的切換時間比傳入的時間舊時，改寫成傳入的時間 */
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

    /** 驗證落地完成後記下寫回時間，並清掉次數、備份名稱與停下的原因，切換時間保留 */
    @Test
    fun finish_落地開始之後_記下時間並清掉次數與備份名稱() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeLandingJournal(handle, clock)
            journal.recordAttempt("backup-1", switchedAtEpochMillis = 2_000)
            journal.recordStop(LandingStop("failed", emptyList()))

            // When
            val isFinished = journal.finish(landedAtEpochMillis = 5_000)

            // Then
            assertTrue(isFinished)
            val status = status()
            assertEquals(LandingProgress(0, null, stop = null), status.landing)
            assertEquals(2_000L, status.primarySwitchedAtEpochMillis)
            assertEquals(5_000L, status.landedAtEpochMillis)
            assertNull(state.value(MigrationMetaKey.LANDING_ATTEMPT_COUNT).valueOrFail())
            assertNull(state.value(MigrationMetaKey.LANDING_BACKUP_NAME).valueOrFail())
        }
    }

    /** 驗證對齊完成兩次時次數累加，結果保留最後一次的內容，備份名稱的引號與反斜線能原樣讀回 */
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

    /** 驗證同一份備份再記一次時次數不變，新增與改寫的筆數累加，刪除的筆數不重複計算 */
    @Test
    fun recordAlignment_同一份備份記第二次_次數不變而新增與更新累加() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeLandingJournal(handle, clock)
            journal.recordAlignment(5, 3, 2, "backup-1")

            // When
            val isRecorded = journal.recordAlignment(0, 1, 2, "backup-1")

            // Then
            assertTrue(isRecorded)
            val expected = AlignmentSummary(1, now.toEpochMilliseconds(), 5, 4, 2, "backup-1")
            assertEquals(expected, status().lastAlignment)
        }
    }

    /** 驗證落地停下的原因在下次開始之前都讀得出來，編號很多或含引號、反斜線與逗號時也能原樣讀回 */
    @Test
    fun recordStop_沒有完成而停下_下次開始之前都讀得到原因() = runTest {
        // 編號裡的引號、反斜線與逗號要能原樣讀回，訂單很多時也要讀得出來
        val orderIds = listOf("""A"1\""", "A,2", "") + List(3_000) { "BL-DRAFT-$it-0123456789abcdef0123456789abcdef" }
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeLandingJournal(handle, clock)
            journal.recordAttempt("backup-1", switchedAtEpochMillis = 2_000)

            // When
            val isRecorded = journal.recordStop(LandingStop("photosMissing", orderIds))
            val stopped = status().landing
            journal.recordAttempt("backup-2", switchedAtEpochMillis = 2_000)

            // Then
            assertTrue(isRecorded)
            assertEquals(LandingProgress(1, "backup-1", LandingStop("photosMissing", orderIds)), stopped)
            assertEquals(LandingProgress(2, "backup-1", stop = null), status().landing)
        }
    }

    /** 驗證停下的原因格式不完整或讀不懂時，讀出來是沒有原因 */
    @Test
    fun recordStop_保存的內容讀不懂_當作沒有原因() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())

            for (json in listOf("", "photosMissing", """{"code":"failed"}""", """{"code":"a","orderIds":["A1"]""")) {
                // When
                state.update(mapOf(MigrationMetaKey.LANDING_STOP to json)).valueOrFail()

                // Then
                assertNull(status().landing.stop, json)
            }
        }
    }

    /** 驗證刪除紀錄之前，每一筆都記成一個問題並寫入成功 */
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

    /** 驗證資料庫沒有開啟時落地的紀錄都沒有寫入，開始落地回傳 `null`，其餘回傳 `false` */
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
                journal.recordStop(LandingStop("failed", emptyList())),
                journal.finish(landedAtEpochMillis = 5_000),
            )

            // Then
            assertNull(attempt)
            assertEquals(listOf(false, false, false, false), results)
        }
    }
}
