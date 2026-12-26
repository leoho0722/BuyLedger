package com.leoho.buyledger.shared.migration

import com.leoho.buyledger.shared.data.MigrationMetaKey
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.test.runTest

/** 以共用資料庫為主要來源之後的紀錄的測試 */
class SharedPrimaryJournalTest {

    /** 驗證切換時記下時間與 checksum，並清除上一段期間沒有完成的落地與對齊 */
    @Test
    fun recordSwitch_留有上一次的落地與對齊_記下切換並清除() = runTest {
        withTestLedger {
            // Given
            markImported()
            state.update(mapOf(MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM to "old")).valueOrFail()
            leaveLandingUnfinished(switchedAtEpochMillis = 1_000)
            val journal = makeSharedPrimaryJournal(handle, clock)
            journal.recordComparison(ComparisonOutcome.MISMATCHED, emptyList(), "alignment-1")
            state.update(mapOf(MigrationMetaKey.ORDERS_MISSING_PHOTOS to """["A1"]""")).valueOrFail()

            // When
            val isRecorded = journal.recordSwitch(switchedAtEpochMillis = 2_000, checksum = "new")

            // Then
            assertTrue(isRecorded)
            val status = status()
            assertEquals(2_000L, status.primarySwitchedAtEpochMillis)
            assertEquals("new", state.value(MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM).valueOrFail())
            assertEquals(LandingProgress(0, null, stop = null), status.landing)
            assertNull(status.alignmentBackupName)
            assertEquals(emptyList(), status.orderIdsMissingPhotos)
        }
    }

    // spectra-scenario: primary-store-switch / Interrupted between the two records
    /** 驗證補寫時不知道 checksum，不留下上一次切換的 checksum */
    @Test
    fun recordSwitch_補寫較新的時間_不留下舊的checksum() = runTest {
        withTestLedger {
            // Given
            markImported()
            val journal = makeSharedPrimaryJournal(handle, clock)
            journal.recordSwitch(switchedAtEpochMillis = 1_000, checksum = "old")

            // When
            val isRecorded = journal.recordSwitch(switchedAtEpochMillis = 2_000, checksum = null)

            // Then
            assertTrue(isRecorded)
            assertEquals(2_000L, status().primarySwitchedAtEpochMillis)
            assertNull(state.value(MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM).valueOrFail())
        }
    }

    // spectra-scenario: primary-store-switch / A landing of the previous build was interrupted
    /** 驗證同一次切換重做時只清除落地，切換的內容與進行中的對齊不變 */
    @Test
    fun recordSwitch_時間相同_只清除沒有完成的落地() = runTest {
        withTestLedger {
            // Given
            markImported()
            val journal = makeSharedPrimaryJournal(handle, clock)
            journal.recordSwitch(switchedAtEpochMillis = 2_000, checksum = "checksum")
            journal.recordComparison(ComparisonOutcome.MISMATCHED, emptyList(), "alignment-1")
            leaveLandingUnfinished(switchedAtEpochMillis = 2_000)

            // When
            val isRecorded = journal.recordSwitch(switchedAtEpochMillis = 2_000, checksum = null)

            // Then
            assertTrue(isRecorded)
            val status = status()
            assertEquals(LandingProgress(0, null, stop = null), status.landing)
            assertEquals(2_000L, status.primarySwitchedAtEpochMillis)
            assertEquals("checksum", state.value(MigrationMetaKey.PRIMARY_SWITCH_CHECKSUM).valueOrFail())
            assertEquals("alignment-1", status.alignmentBackupName)
        }
    }

    // spectra-scenario: primary-store-switch / The recorded primary store was never filled
    /** 驗證沒有匯入完成標記的資料庫不會被記成主要來源 */
    @Test
    fun recordSwitch_匯入沒有完成_不寫入() = runTest {
        withTestLedger {
            // Given
            assertNull(makeSession().begin())
            val journal = makeSharedPrimaryJournal(handle, clock)

            // When
            val isRecorded = journal.recordSwitch(switchedAtEpochMillis = 2_000, checksum = "checksum")

            // Then
            assertFalse(isRecorded)
            assertEquals(emptyStatus, status())
        }
    }

    // spectra-scenario: shadow-dual-write / A mismatch after the switch
    /** 驗證切換後的不符計入次數與問題，但不標記待重建 */
    @Test
    fun recordComparison_資料不同_記下差異與備份名稱而不標記待重建() = runTest {
        withTestLedger {
            // Given
            markImported()
            val journal = makeSharedPrimaryJournal(handle, clock)
            val finding = MigrationFinding("recordHashMismatch", "order", "A1", "")

            // When
            val record = journal.recordComparison(ComparisonOutcome.MISMATCHED, listOf(finding), "alignment-1")

            // Then
            assertEquals(PrimaryComparisonRecord("alignment-1"), record)
            val status = status()
            val expected = ShadowStatistics(
                startedAtEpochMillis = null,
                writeCount = 0,
                checkCount = 1,
                mismatchCount = 1,
                queueLostCount = 0,
                lastCheckAtEpochMillis = now.toEpochMilliseconds(),
                lastCheckOutcome = ComparisonOutcome.MISMATCHED,
            )
            assertEquals(expected, status.shadow)
            assertFalse(status.isRebuildPending)
            assertEquals(listOf("A1"), status.issues.map { it.reference })
            assertEquals("alignment-1", status.alignmentBackupName)
        }
    }

    // spectra-scenario: primary-store-switch / The alignment is interrupted
    /** 驗證中斷後續做時沿用第一次的備份，結束後才使用新的名稱 */
    @Test
    fun recordComparison_對齊還沒結束_沿用第一次的備份名稱() = runTest {
        withTestLedger {
            // Given
            markImported()
            val journal = makeSharedPrimaryJournal(handle, clock)
            journal.recordComparison(ComparisonOutcome.MISMATCHED, emptyList(), "alignment-1")

            // When
            val resumed = journal.recordComparison(ComparisonOutcome.MISMATCHED, emptyList(), "alignment-2")
            val matched = journal.recordComparison(ComparisonOutcome.MATCHED, emptyList(), plannedBackupName = null)
            val isFinished = journal.finishAlignment(emptyList())
            val next = journal.recordComparison(ComparisonOutcome.MISMATCHED, emptyList(), "alignment-3")

            // Then
            assertEquals(PrimaryComparisonRecord("alignment-1"), resumed)
            assertEquals(PrimaryComparisonRecord("alignment-1"), matched)
            assertTrue(isFinished)
            assertEquals(PrimaryComparisonRecord("alignment-3"), next)
        }
    }

    // spectra-scenario: primary-store-switch / A photo missing from both stores
    /** 驗證照片找不到的訂單可以原樣讀回，下一次結束時整份取代 */
    @Test
    fun finishAlignment_照片找不到的訂單_讀回原本的編號並由下一次取代() = runTest {
        // 編號裡的引號、反斜線與逗號要能原樣讀回
        val orderIds = listOf("""A"1\""", "A,2", "A3")
        withTestLedger {
            // Given
            markImported()
            val journal = makeSharedPrimaryJournal(handle, clock)

            // When
            val isRecorded = journal.finishAlignment(orderIds)
            val recorded = status().orderIdsMissingPhotos
            journal.finishAlignment(emptyList())

            // Then
            assertTrue(isRecorded)
            assertEquals(orderIds, recorded)
            assertEquals(emptyList(), status().orderIdsMissingPhotos)
            assertNull(state.value(MigrationMetaKey.ORDERS_MISSING_PHOTOS).valueOrFail())
        }
    }

    /** 驗證讀不懂的清單不會讓整個狀態讀不出來 */
    @Test
    fun status_照片找不到的訂單讀不懂_當作沒有() = runTest {
        withTestLedger {
            // Given
            markImported()
            state.update(mapOf(MigrationMetaKey.ORDERS_MISSING_PHOTOS to """["A1", "A2"]""")).valueOrFail()

            // When
            val orderIds = status().orderIdsMissingPhotos

            // Then
            assertEquals(emptyList(), orderIds)
        }
    }

    /** 驗證資料庫沒有開啟時每個操作都說得出沒有寫入 */
    @Test
    fun 全部操作_資料庫沒有開啟_回報沒有寫入() = runTest {
        withTestLedger {
            // Given
            val journal = makeSharedPrimaryJournal(handle, clock)

            // When
            val isSwitchRecorded = journal.recordSwitch(switchedAtEpochMillis = 1, checksum = null)
            val comparison = journal.recordComparison(ComparisonOutcome.MATCHED, emptyList(), plannedBackupName = null)
            val isFinished = journal.finishAlignment(emptyList())

            // Then
            assertFalse(isSwitchRecorded)
            assertNull(comparison)
            assertFalse(isFinished)
        }
    }

    /** 開啟資料庫並寫入匯入完成的標記 */
    private suspend fun MigrationTestLedger.markImported() {
        assertNull(makeSession().begin())
        state.update(mapOf(MigrationMetaKey.IMPORT_COMPLETED_AT to "100")).valueOrFail()
    }

    /**
     * 留下一次停在途中的落地
     *
     * @param switchedAtEpochMillis 落地當時狀態檔的切換時間
     */
    private suspend fun MigrationTestLedger.leaveLandingUnfinished(switchedAtEpochMillis: Long) {
        val journal = makeLandingJournal(handle, clock)
        journal.recordAttempt("landing-1", switchedAtEpochMillis)
        journal.recordStop(LandingStop("failed", listOf("A1")))
    }
}
