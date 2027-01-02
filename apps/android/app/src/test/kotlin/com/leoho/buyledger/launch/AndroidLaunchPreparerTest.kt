@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.launch

import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.data.LaunchFailure
import com.leoho.buyledger.shared.data.LaunchFailureReason
import com.leoho.buyledger.shared.data.LaunchLedger
import com.leoho.buyledger.shared.data.LaunchLedgerResult
import com.leoho.buyledger.shared.data.LaunchResolution
import com.leoho.buyledger.shared.data.MoveLedgerAsideResult
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Instant

/** 測試 Android 的啟動準備，帳本以 [MockLaunchLedger] 代替 */
class AndroidLaunchPreparerTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("launch-preparer").toFile()

    /** 還沒做完的移開 */
    private val moveRecord = LedgerMoveRecord(File(directory, "no_backup/ledger-move.txt"))

    /** 中斷次數的檔案 */
    private val interruptionFile = File(directory, "no_backup/launch-interruptions.txt")

    /** 連續幾次在開啟帳本的途中結束 */
    private val interruptionCounter = LaunchInterruptionCounter(interruptionFile)

    /** 這台裝置有沒有開啟過帳本 */
    private val openedRecord = LedgerOpenedRecord(File(directory, "no_backup/ledger-opened"))

    /** 檔案確定毀損 */
    private val damaged = LaunchLedgerResult.Failed(LaunchFailureReason.DAMAGED, errorType = "IOException")

    /** 這次打不開，檔案沒有被判定毀損 */
    private val notOpened = LaunchLedgerResult.Failed(LaunchFailureReason.UNREADABLE, errorType = "IOException")

    /** 建立不出空的帳本 */
    private val notCreated = LaunchLedgerResult.Failed(LaunchFailureReason.NOT_CREATED, errorType = "IOException")

    /** 帳本由較新的版本寫入 */
    private val newerSchema = LaunchLedgerResult.Failed(LaunchFailureReason.NEWER_SCHEMA, errorType = null)

    /** 放被移開的帳本的目錄 */
    private val movedAsideDirectory = File(directory, "files/LedgerMovedAside")

    /** 記錄下來的失敗 */
    private val warnings = mutableListOf<String>()

    /** 移開帳本的時間 */
    private val clock = TestClock(Instant.parse("2026-12-24T09:30:15.123Z"))

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        setRecordWritable(true)
        directory.deleteRecursively()
    }

    // spectra-scenario: android-app / First launch on a new device
    /** 驗證沒有帳本時建立空的帳本，並回報沒有舊版資料 */
    @Test
    fun prepare_沒有帳本_建立空的帳本() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = LaunchLedgerResult.Missing)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openAndCheck", "create"), ledger.calls)
    }

    /** 驗證帳本可以使用時清理照片，並回報可以使用 */
    @Test
    fun prepare_帳本完好_清理照片() = runTest {
        // Given
        val ledger = MockLaunchLedger()

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openAndCheck", "cleanUpPhotos"), ledger.calls)
    }

    // spectra-scenario: android-app / Launching with a corrupted database file
    /** 驗證檔案毀損時先提供再試一次，移開列在後面，不建立、不移開也不清理照片 */
    @Test
    fun prepare_檔案毀損_先提供再試一次而且不做其他事() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = damaged)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(
            readiness.last(),
            LaunchFailureReason.DAMAGED,
            LaunchResolution.RETRY,
            LaunchResolution.MOVE_ASIDE,
        )
        assertEquals(listOf("openAndCheck"), ledger.calls)
    }

    // spectra-scenario: android-app / The ledger cannot be opened this time
    /** 驗證檔案沒有被判定毀損時先提供再試一次，移開列在後面，而且不建立、不移開也不清理照片 */
    @Test
    fun prepare_這次打不開_先提供再試一次() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = notOpened)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(
            readiness.last(),
            LaunchFailureReason.UNREADABLE,
            LaunchResolution.RETRY,
            LaunchResolution.MOVE_ASIDE,
        )
        assertEquals(listOf("openAndCheck"), ledger.calls)
    }

    // spectra-scenario: android-app / The upgrade does not complete
    /** 驗證沒有更新完成時只提供再試一次，不提供移開，也不建立帳本 */
    @Test
    fun prepare_沒有更新完成_只提供再試一次() = runTest {
        // Given
        val failure = LaunchLedgerResult.Failed(LaunchFailureReason.NOT_UPGRADED, errorType = "SQLiteFullException")
        val ledger = MockLaunchLedger(openResult = failure)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(readiness.last(), LaunchFailureReason.NOT_UPGRADED, LaunchResolution.RETRY)
        assertEquals(listOf("openAndCheck"), ledger.calls)
    }

    /** 驗證帳本由較新版本寫入時說明原因，不修改帳本 */
    @Test
    fun prepare_帳本的版本較新_說明原因() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = newerSchema)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(readiness.last(), LaunchFailureReason.NEWER_SCHEMA, LaunchResolution.MOVE_ASIDE)
        assertEquals(listOf("openAndCheck"), ledger.calls)
    }

    // spectra-scenario: persistence-failure-recovery / Failure is readable in a release build of the Android app
    /** 驗證打不開、毀損與建立不出帳本各記一則原因與例外型別 */
    @Test
    fun prepare_帳本不能使用_記下原因與例外型別() = runTest {
        // Given
        val ledgers = listOf(
            MockLaunchLedger(openResult = notOpened),
            MockLaunchLedger(openResult = damaged),
            MockLaunchLedger(openResult = LaunchLedgerResult.Missing, createResult = notCreated),
            MockLaunchLedger(openResult = LaunchLedgerResult.Failed(LaunchFailureReason.DAMAGED, errorType = null)),
        )

        // When
        ledgers.forEach { prepare(makePreparer(it)) }

        // Then
        assertEquals(
            listOf(
                "帳本不能使用：UNREADABLE，IOException",
                "帳本不能使用：DAMAGED，IOException",
                "帳本不能使用：NOT_CREATED，IOException",
                "帳本不能使用：DAMAGED",
            ),
            warnings,
        )
    }

    /** 驗證建立不出帳本時只提供再試一次，沒有帳本可以移開 */
    @Test
    fun prepare_建立不出帳本_只提供再試一次() = runTest {
        // Given
        val ledger = MockLaunchLedger(
            openResult = LaunchLedgerResult.Missing,
            createResult = notCreated,
        )

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(readiness.last(), LaunchFailureReason.NOT_CREATED, LaunchResolution.RETRY)
    }

    // spectra-scenario: android-app / Confirming the move
    /** 驗證移開之前已經記下目標，做完之後刪除紀錄並回報可以使用 */
    @Test
    fun resolve_確認移開_先記下目標再移開() = runTest {
        // Given
        var recorded: LedgerMove? = null
        val ledger =
            MockLaunchLedger(openResult = damaged, onCall = { if (it == "moveAside") recorded = moveRecord.read() })
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertEquals(LedgerMove("20261224T093015123Z", LaunchFailureReason.DAMAGED), recorded)
        assertEquals(listOf(File(movedAsideDirectory, "20261224T093015123Z")), ledger.moveTargets)
        assertNull(moveRecord.read())
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
    }

    /** 驗證記不下目標時不移開，並說明沒有做完 */
    @Test
    fun resolve_記不下目標_不移開() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = damaged)
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        setRecordWritable(false)

        // When
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LaunchFailureReason.DAMAGED,
            LaunchResolution.RETRY,
            LaunchResolution.MOVE_ASIDE,
            hasFailedResolution = true,
        )
        assertEquals(emptyList(), ledger.moveTargets)
    }

    // spectra-scenario: android-app / Retrying opens the ledger
    /** 驗證再試一次時重新開啟並檢查帳本，成功後可以使用，沒有移開也沒有建立 */
    @Test
    fun resolve_再試一次後打得開_可以使用() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = notOpened)
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        ledger.openResult = LaunchLedgerResult.Usable

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openAndCheck", "openAndCheck", "cleanUpPhotos"), ledger.calls)
    }

    // spectra-scenario: android-app / Retrying fails again
    /** 驗證再試一次仍打不開時標記為沒有做完，畫面才會說明 */
    @Test
    fun resolve_再試一次仍打不開_標記為沒有做完() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = notOpened)
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LaunchFailureReason.UNREADABLE,
            LaunchResolution.RETRY,
            LaunchResolution.MOVE_ASIDE,
            hasFailedResolution = true,
        )
    }

    /** 驗證再試一次仍建立不出帳本時標記為沒有做完 */
    @Test
    fun resolve_再試一次仍建立不出帳本_標記為沒有做完() = runTest {
        // Given
        val ledger = MockLaunchLedger(
            openResult = LaunchLedgerResult.Missing,
            createResult = notCreated,
        )
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LaunchFailureReason.NOT_CREATED,
            LaunchResolution.RETRY,
            hasFailedResolution = true,
        )
    }

    /** 驗證再試一次才發現檔案毀損時改為說明毀損 */
    @Test
    fun resolve_再試一次發現毀損_說明毀損() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = notOpened)
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        ledger.openResult = damaged

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LaunchFailureReason.DAMAGED,
            LaunchResolution.RETRY,
            LaunchResolution.MOVE_ASIDE,
        )
    }

    // spectra-scenario: android-app / The move is interrupted
    /** 驗證啟動時有還沒做完的移開，以同一個目標做完，期間不開啟原本的帳本 */
    @Test
    fun prepare_有還沒做完的移開_先以同一個目標做完() = runTest {
        // Given
        moveRecord.write(LedgerMove("20261223T000000000Z", LaunchFailureReason.DAMAGED))
        val ledger = MockLaunchLedger(openResult = damaged)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals("moveAside", ledger.calls.first())
        assertEquals(listOf(File(movedAsideDirectory, "20261223T000000000Z")), ledger.moveTargets)
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertNull(moveRecord.read())
    }

    /** 驗證啟動時接著移開仍沒有做完時，說明移開之前的原因，而不是一律說打不開 */
    @Test
    fun prepare_接著移開仍沒有做完_說明原本的原因() = runTest {
        val resolutions = mapOf(
            LaunchFailureReason.DAMAGED to arrayOf(LaunchResolution.RETRY, LaunchResolution.MOVE_ASIDE),
            LaunchFailureReason.NEWER_SCHEMA to arrayOf(LaunchResolution.MOVE_ASIDE),
        )
        for ((reason, expected) in resolutions) {
            // Given
            moveRecord.write(LedgerMove("20261223T000000000Z", reason))
            val ledger = MockLaunchLedger(
                moveResults = ArrayDeque(listOf(MoveLedgerAsideResult.DIRECTORY_NOT_MOVED)),
            )

            // When
            val readiness = prepare(makePreparer(ledger))

            // Then
            assertFailure(readiness.last(), reason, *expected, hasFailedResolution = true)
            assertEquals(listOf("moveAside"), ledger.calls)
        }
    }

    // spectra-scenario: android-app / The move finished but its record remains
    /** 驗證目標與新的帳本都在時當作已經做完，刪除紀錄後照一般方式開啟，不再移開 */
    @Test
    fun prepare_已經做完但紀錄還在_刪除紀錄後開啟帳本() = runTest {
        // Given
        File(movedAsideDirectory, "20261223T000000000Z").mkdirs()
        moveRecord.write(LedgerMove("20261223T000000000Z", LaunchFailureReason.DAMAGED))
        val ledger = MockLaunchLedger()

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openAndCheck", "cleanUpPhotos"), ledger.calls)
        assertNull(moveRecord.read())
        assertEquals(emptyList(), warnings)
    }

    /** 驗證做完之後的紀錄刪不掉時留下記錄，帳本照樣開啟；新的帳本之後毀損時移到新的目標 */
    @Test
    fun prepare_已經做完但紀錄刪不掉_仍開啟帳本() = runTest {
        // Given
        File(movedAsideDirectory, "20261223T000000000Z").mkdirs()
        moveRecord.write(LedgerMove("20261223T000000000Z", LaunchFailureReason.DAMAGED))
        val ledger = MockLaunchLedger(openResult = damaged)
        val preparer = makePreparer(ledger)
        setRecordWritable(false)

        // When
        val readiness = prepare(preparer)
        val opened = readiness.last()
        setRecordWritable(true)
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(opened))
        runCurrent()

        // Then
        assertFailure(opened, LaunchFailureReason.DAMAGED, LaunchResolution.RETRY, LaunchResolution.MOVE_ASIDE)
        assertTrue("沒有刪除移開帳本的紀錄" in warnings)
        assertEquals(listOf(File(movedAsideDirectory, "20261224T093015123Z")), ledger.moveTargets)
    }

    /** 驗證移開還沒開始而使用者改選再試一次時，取消移開並開啟原本的帳本 */
    @Test
    fun resolve_移開沒有開始而改選再試一次_取消移開() = runTest {
        // Given
        val ledger = MockLaunchLedger(
            openResult = notOpened,
            moveResults = ArrayDeque(listOf(MoveLedgerAsideResult.DIRECTORY_NOT_MOVED)),
        )
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        ledger.openResult = LaunchLedgerResult.Usable

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertEquals(1, ledger.moveTargets.size)
        assertNull(moveRecord.read())
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
    }

    // spectra-scenario: android-app / The directory could not be moved
    /** 驗證取消移開後仍打不開時，不再說明下次會接著移開 */
    @Test
    fun resolve_取消移開後仍打不開_不說明會接著移開() = runTest {
        // Given
        val ledger = MockLaunchLedger(
            openResult = notOpened,
            moveResults = ArrayDeque(listOf(MoveLedgerAsideResult.DIRECTORY_NOT_MOVED)),
        )
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        val hadUnfinishedMove = decodeFailure(readiness.last()).hasUnfinishedMove

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertTrue(hadUnfinishedMove)
        assertFailure(
            readiness.last(),
            LaunchFailureReason.UNREADABLE,
            LaunchResolution.RETRY,
            LaunchResolution.MOVE_ASIDE,
            hasFailedResolution = true,
        )
        assertFalse(decodeFailure(readiness.last()).hasUnfinishedMove)
        assertNull(moveRecord.read())
    }

    /** 驗證取消移開時刪不掉紀錄就不開啟帳本，否則下次啟動會移走正在使用的帳本 */
    @Test
    fun resolve_取消移開時刪不掉紀錄_不開啟帳本() = runTest {
        // Given
        val ledger = MockLaunchLedger(
            openResult = notOpened,
            moveResults = ArrayDeque(listOf(MoveLedgerAsideResult.DIRECTORY_NOT_MOVED)),
        )
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        setRecordWritable(false)

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LaunchFailureReason.UNREADABLE,
            LaunchResolution.RETRY,
            LaunchResolution.MOVE_ASIDE,
            hasFailedResolution = true,
        )
        assertTrue(decodeFailure(readiness.last()).hasUnfinishedMove)
        assertEquals(listOf("openAndCheck", "moveAside"), ledger.calls)
        assertEquals(1, warnings.count { it == "沒有刪除移開帳本的紀錄" })
    }

    /** 驗證目錄沒有移開時保留紀錄並說明沒有做完，再試一次仍使用同一個目標 */
    @Test
    fun resolve_目錄沒有移開_再試一次使用同一個目標() = runTest {
        // Given
        val ledger = MockLaunchLedger(
            openResult = damaged,
            moveResults = ArrayDeque(listOf(MoveLedgerAsideResult.DIRECTORY_NOT_MOVED)),
        )
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        val failed = assertIs<LaunchReadiness.NeedsResolution>(readiness.last())
        clock.current = Instant.parse("2026-12-24T10:00:00Z")
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, failed.explanation)
        runCurrent()

        // Then
        assertTrue(failed.hasFailedResolution)
        assertTrue(decodeFailure(failed).hasUnfinishedMove)
        val target = File(movedAsideDirectory, "20261224T093015123Z")
        assertEquals(listOf(target, target), ledger.moveTargets)
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
    }

    /** 驗證已經移開但建立不出新的帳本時，再試一次會以同一個目標接著做 */
    @Test
    fun resolve_移開後建立不出帳本_再試一次接著做() = runTest {
        // Given
        val ledger = MockLaunchLedger(
            openResult = damaged,
            moveResults = ArrayDeque(listOf(MoveLedgerAsideResult.DATABASE_NOT_CREATED)),
        )
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        val failed = readiness.last()
        preparer.resolve(LaunchResolution.RETRY.code, explanation(failed))
        runCurrent()

        // Then
        assertFailure(failed, LaunchFailureReason.NOT_CREATED, LaunchResolution.RETRY, hasFailedResolution = true)
        assertEquals(2, ledger.moveTargets.size)
        assertEquals(1, ledger.moveTargets.toSet().size)
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
    }

    /** 驗證同一個時間已經移開過一次時，另外取名而不覆蓋 */
    @Test
    fun resolve_已經有同名的目錄_加上編號() = runTest {
        // Given
        File(movedAsideDirectory, "20261224T093015123Z").mkdirs()
        val ledger = MockLaunchLedger(openResult = damaged)
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))

        // Then
        assertEquals(listOf(File(movedAsideDirectory, "20261224T093015123Z-2")), ledger.moveTargets)
    }

    // region 連續中斷

    // spectra-scenario: android-app / Three interrupted launches
    /** 驗證連續三次停在開啟或清理照片的途中之後，下次啟動不開啟帳本，先提供再試一次 */
    @Test
    fun prepare_連續三次在途中結束_不再自動開啟() = runTest {
        // Given
        for (stoppedCall in listOf("openAndCheck", "cleanUpPhotos", "openAndCheck")) {
            prepare(makePreparer(makeStoppingLedger(stoppedCall)))
        }
        val ledger = MockLaunchLedger()

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(
            readiness.last(),
            LaunchFailureReason.OPENING_INTERRUPTED,
            LaunchResolution.RETRY,
            LaunchResolution.MOVE_ASIDE,
        )
        assertEquals(emptyList(), ledger.calls)
        assertEquals(3, interruptionCounter.read())
    }

    // spectra-scenario: android-app / Retrying after three interrupted launches
    /** 驗證中斷三次後再試一次而帳本可以使用時歸零，下次啟動照常開啟 */
    @Test
    fun resolve_中斷三次後再試一次成功_下次照常開啟() = runTest {
        // Given
        setInterruptions(3)
        val ledger = MockLaunchLedger()
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()
        val relaunched = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), relaunched.last())
        assertEquals(emptyList(), ledger.moveTargets)
        assertFalse(interruptionFile.exists())
    }

    /** 驗證再試一次的途中又結束時，下次啟動仍然不自動開啟 */
    @Test
    fun resolve_再試一次的途中又結束_下次仍不開啟() = runTest {
        // Given
        setInterruptions(3)
        val preparer = makePreparer(makeStoppingLedger("openAndCheck"))
        val explanation = explanation(prepare(preparer).last())

        // When
        backgroundScope.launch { preparer.resolve(LaunchResolution.RETRY.code, explanation) }
        runCurrent()
        val readiness = prepare(makePreparer(MockLaunchLedger()))

        // Then
        assertEquals(4, interruptionCounter.read())
        assertEquals(LaunchFailureReason.OPENING_INTERRUPTED, decodeFailure(readiness.last()).reason)
    }

    /** 驗證開啟與清理照片的當下次數已經寫入而且還沒歸零，不能使用時也歸零 */
    @Test
    fun prepare_開啟與清理照片_有結果之後才歸零() = runTest {
        // Given
        val counts = mutableListOf<Int>()
        val usable = MockLaunchLedger(onCall = { counts += interruptionCounter.read() })
        setInterruptions(2)

        // When
        prepare(makePreparer(usable))
        val isResetAfterUsable = !interruptionFile.exists()
        setInterruptions(2)
        prepare(makePreparer(MockLaunchLedger(openResult = damaged)))

        // Then
        assertEquals(listOf(3, 3), counts)
        assertTrue(isResetAfterUsable)
        assertFalse(interruptionFile.exists())
    }

    // spectra-scenario: android-app / No ledger exists
    /** 驗證沒有資料庫檔案時不受次數限制，建立的途中也不增加次數 */
    @Test
    fun prepare_沒有資料庫檔案_不計次也不擋() = runTest {
        // Given
        setInterruptions(3)
        val counts = mutableListOf<Int>()
        val ledger = MockLaunchLedger(
            openResult = LaunchLedgerResult.Missing,
            isDatabaseFilePresent = false,
            onCall = { counts += interruptionCounter.read() },
        )

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openAndCheck", "create"), ledger.calls)
        assertEquals(listOf(3, 3), counts)
    }

    // spectra-scenario: android-app / The count cannot be written
    /** 驗證次數寫不進去時照常開啟帳本，只留下紀錄 */
    @Test
    fun prepare_次數寫不進去_照常開啟() = runTest {
        // Given
        val ledger = MockLaunchLedger()
        val preparer = makePreparer(ledger)
        setRecordWritable(false)

        // When
        val readiness = prepare(preparer)

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(1, warnings.count { it.startsWith("沒有記下開啟帳本的次數") })
    }

    // spectra-scenario: android-app / A move is unfinished after three interrupted launches
    /** 驗證還沒做完的移開不受次數影響，做完之後歸零 */
    @Test
    fun prepare_中斷三次而且有還沒做完的移開_先做完移開() = runTest {
        // Given
        setInterruptions(3)
        moveRecord.write(LedgerMove("20261223T000000000Z", LaunchFailureReason.OPENING_INTERRUPTED))
        val countsWhileOpening = mutableListOf<Int>()
        val ledger = MockLaunchLedger(
            onCall = { if (it == "openAndCheck") countsWhileOpening += interruptionCounter.read() },
        )

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(listOf(File(movedAsideDirectory, "20261223T000000000Z")), ledger.moveTargets)
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf(1), countsWhileOpening)
        assertFalse(interruptionFile.exists())
    }

    // spectra-scenario: android-app / The move finished but the count remains
    /** 驗證移開其實已經做完時，不把之前的次數算在新的帳本上 */
    @Test
    fun prepare_移開已經做完而次數還在_開啟新的帳本() = runTest {
        // Given
        setInterruptions(3)
        File(movedAsideDirectory, "20261223T000000000Z").mkdirs()
        moveRecord.write(LedgerMove("20261223T000000000Z", LaunchFailureReason.OPENING_INTERRUPTED))
        val ledger = MockLaunchLedger()

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(emptyList(), ledger.moveTargets)
    }

    // endregion

    // region 帳本遺失

    // spectra-scenario: android-app / The ledger disappears after it was used
    /** 驗證使用過的帳本不見時，每次啟動都說明遺失，不建立空的帳本 */
    @Test
    fun prepare_使用過的帳本不見_每次都顯示遺失() = runTest {
        // Given
        prepare(makePreparer(MockLaunchLedger()))
        val ledger = makeMissingLedger()

        // When
        val launches = List(2) { prepare(makePreparer(ledger)).last() }

        // Then
        for (readiness in launches) {
            assertFailure(readiness, LaunchFailureReason.MISSING, LaunchResolution.START_EMPTY)
        }
        assertEquals(listOf("openAndCheck", "openAndCheck"), ledger.calls)
    }

    /** 驗證第一次建立的途中結束時，下次啟動接著建立，不說成遺失 */
    @Test
    fun prepare_第一次建立的途中結束_接著建立() = runTest {
        // Given
        prepare(makePreparer(makeMissingLedger(onCall = { if (it == "create") awaitCancellation() })))

        // When
        val readiness = prepare(makePreparer(makeMissingLedger()))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertTrue(openedRecord.exists())
    }

    // spectra-scenario: android-app / Starting again when no ledger directory exists
    /** 驗證帳本遺失而使用者確認後建立空的帳本，不記移開的目標，下次啟動開啟同一份帳本 */
    @Test
    fun resolve_帳本遺失而從空白開始_下次開啟同一份帳本() = runTest {
        // Given
        openedRecord.write()
        val ledger = makeMissingLedger()
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LaunchResolution.START_EMPTY.code, explanation(readiness.last()))
        runCurrent()
        val relaunched = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), relaunched.last())
        assertEquals(1, ledger.calls.count { it == "create" })
        assertEquals(emptyList(), ledger.moveTargets)
        assertNull(moveRecord.read())
        assertFalse(movedAsideDirectory.exists())
    }

    // spectra-scenario: android-app / The empty ledger is not created completely after the confirmation
    /** 驗證確認後建立失敗而只留下空的檔案時，再試一次與重新啟動都直接建立，不再說明遺失 */
    @Test
    fun resolve_確認後沒有建立完成_直接接著建立() = runTest {
        for (resolution in listOf(LaunchResolution.START_EMPTY, LaunchResolution.MOVE_ASIDE)) {
            for (isRelaunched in listOf(false, true)) {
                // Given
                openedRecord.write()
                val ledger = if (resolution == LaunchResolution.START_EMPTY) {
                    makeMissingLedger(createResult = notCreated)
                } else {
                    MockLaunchLedger(
                        openResult = damaged,
                        moveResults = ArrayDeque(listOf(MoveLedgerAsideResult.DATABASE_NOT_CREATED)),
                    )
                }
                val preparer = makePreparer(ledger)
                val readiness = prepare(preparer)
                preparer.resolve(resolution.code, explanation(readiness.last()))
                runCurrent()
                val reason = decodeFailure(readiness.last()).reason
                ledger.openResult = LaunchLedgerResult.Missing
                ledger.isDatabaseFilePresent = true
                ledger.createResult = LaunchLedgerResult.Usable

                // When
                val result = if (isRelaunched) {
                    prepare(makePreparer(ledger)).last()
                } else {
                    preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
                    runCurrent()
                    readiness.last()
                }

                // Then
                assertEquals(LaunchFailureReason.NOT_CREATED, reason)
                assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), result)
                assertEquals("create", ledger.calls.last())
            }
        }
    }

    /** 驗證記下目標之後、記下使用者的同意之前結束時，下次啟動仍直接得到空白帳本 */
    @Test
    fun prepare_記下目標而還沒記下同意就結束_直接得到空白帳本() = runTest {
        // Given
        openedRecord.write()
        moveRecord.write(LedgerMove("20261223T000000000Z", LaunchFailureReason.DAMAGED))
        var isConfirmed = false
        val ledger = MockLaunchLedger(
            openResult = damaged,
            onCall = { if (it == "moveAside") isConfirmed = !openedRecord.exists() },
        )

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertTrue(isConfirmed)
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
    }

    /** 驗證取消移開之後帳本不見時，仍說明遺失而不直接建立 */
    @Test
    fun resolve_取消移開之後帳本不見_顯示遺失() = runTest {
        // Given
        openedRecord.write()
        val ledger = MockLaunchLedger(
            openResult = damaged,
            moveResults = ArrayDeque(listOf(MoveLedgerAsideResult.DIRECTORY_NOT_MOVED)),
        )
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        val isConfirmed = !openedRecord.exists()

        // When
        preparer.resolve(LaunchResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()
        val relaunched = prepare(makePreparer(makeMissingLedger()))

        // Then
        assertTrue(isConfirmed)
        assertFailure(relaunched.last(), LaunchFailureReason.MISSING, LaunchResolution.START_EMPTY)
    }

    /** 驗證記不下使用者的同意時，不移開也不建立，並說明沒有做完 */
    @Test
    fun resolve_記不下同意_不移開也不建立() = runTest {
        val confirmations = listOf(
            makeMissingLedger() to LaunchResolution.START_EMPTY,
            MockLaunchLedger(openResult = damaged) to LaunchResolution.MOVE_ASIDE,
        )
        for ((ledger, resolution) in confirmations) {
            // Given
            openedRecord.write()
            val preparer = makePreparer(ledger)
            val readiness = prepare(preparer)
            setRecordWritable(false)

            // When
            preparer.resolve(resolution.code, explanation(readiness.last()))
            runCurrent()
            setRecordWritable(true)

            // Then
            assertTrue(assertIs<LaunchReadiness.NeedsResolution>(readiness.last()).hasFailedResolution)
            assertEquals(listOf("openAndCheck"), ledger.calls)
        }
    }

    /** 驗證開啟過的紀錄寫不進去時照常使用帳本 */
    @Test
    fun prepare_開啟過的紀錄寫不進去_照常使用() = runTest {
        // Given
        setRecordWritable(false)

        // When
        val readiness = prepare(makePreparer(MockLaunchLedger()))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(1, warnings.count { it.startsWith("沒有記下開啟過帳本") })
    }

    /** 驗證移開的紀錄一直留著而新的帳本後來不見時，說明遺失，不當成還沒建立 */
    @Test
    fun prepare_移開已經做完而新的帳本不見_顯示遺失() = runTest {
        // Given
        File(movedAsideDirectory, "20261223T000000000Z").mkdirs()
        moveRecord.write(LedgerMove("20261223T000000000Z", LaunchFailureReason.DAMAGED))
        openedRecord.write()
        val ledger = makeMissingLedger()

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(readiness.last(), LaunchFailureReason.MISSING, LaunchResolution.START_EMPTY)
        assertEquals(emptyList(), ledger.moveTargets)
    }

    // endregion

    /** 驗證原因已經改變，或處置沒有列出時不執行 */
    @Test
    fun resolve_原因不同或沒有這個處置_不執行() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = newerSchema)
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        val failure = readiness.last()

        // When
        preparer.resolve(LaunchResolution.MOVE_ASIDE.code, explanation = "UNREADABLE")
        preparer.resolve(LaunchResolution.RETRY.code, explanation(failure))
        runCurrent()

        // Then
        assertEquals(listOf("openAndCheck"), ledger.calls)
        assertEquals(failure, readiness.last())
    }

    /**
     * 建立受測的啟動準備
     *
     * @param ledger 代替帳本的物件
     * @return 使用這個測試的目錄與時間的啟動準備
     */
    private fun TestScope.makePreparer(ledger: LaunchLedger) = AndroidLaunchPreparer(
        ledger = ledger,
        moveRecord = moveRecord,
        interruptionCounter = interruptionCounter,
        openedRecord = openedRecord,
        movedAsideDirectory = movedAsideDirectory,
        clock = clock,
        ioDispatcher = StandardTestDispatcher(testScheduler),
        logWarning = { warnings += it },
    )

    /**
     * 建立資料庫檔案不存在的帳本
     *
     * @param createResult 建立空帳本的結果
     * @param onCall 每次呼叫的當下執行
     * @return 開啟時回報沒有帳本的替身
     */
    private fun makeMissingLedger(
        createResult: LaunchLedgerResult = LaunchLedgerResult.Usable,
        onCall: suspend (String) -> Unit = {},
    ) = MockLaunchLedger(
        openResult = LaunchLedgerResult.Missing,
        createResult = createResult,
        isDatabaseFilePresent = false,
        onCall = onCall,
    )

    /**
     * 建立停在其中一個呼叫的帳本，代表行程在那裡結束
     *
     * @param stoppedCall 不會返回的函式名稱
     * @return 其他呼叫照常成功的帳本
     */
    private fun makeStoppingLedger(stoppedCall: String) =
        MockLaunchLedger(onCall = { if (it == stoppedCall) awaitCancellation() })

    /**
     * 寫入連續中斷的次數
     *
     * @param count 次數
     */
    private fun setInterruptions(count: Int) = repeat(count) { interruptionCounter.increment() }

    /**
     * 設定移開的紀錄能不能寫入與刪除；電腦上的檔案系統以目錄的權限決定
     *
     * @param isWritable 是否可以寫入
     */
    private fun setRecordWritable(isWritable: Boolean) {
        val recordDirectory = File(directory, "no_backup")
        recordDirectory.mkdirs()
        assertTrue(recordDirectory.setWritable(isWritable))
    }

    /**
     * 開始準備，等到沒有工作可以做
     *
     * @param preparer 受測的啟動準備
     * @return 收到的結果；之後的結果會繼續加入
     */
    private fun TestScope.prepare(preparer: AndroidLaunchPreparer): List<LaunchReadiness> {
        val received = mutableListOf<LaunchReadiness>()
        val emitter = object : LaunchReadinessEmitter {
            override fun emit(readiness: LaunchReadiness) {
                received += readiness
            }
        }
        backgroundScope.launch { preparer.prepare(emitter) }
        runCurrent()
        return received
    }

    /**
     * 確認帳本不能使用的原因、處置與順序
     *
     * @param readiness 要檢查的結果
     * @param reason 預期的原因
     * @param resolutions 預期的處置，依顯示的順序
     * @param hasFailedResolution 預期是否標記上一次的處置沒有做完
     */
    private fun assertFailure(
        readiness: LaunchReadiness,
        reason: LaunchFailureReason,
        vararg resolutions: LaunchResolution,
        hasFailedResolution: Boolean = false,
    ) {
        val needsResolution = assertIs<LaunchReadiness.NeedsResolution>(readiness)
        assertEquals(reason, decodeFailure(needsResolution).reason)
        assertEquals(resolutions.map { it.code }, needsResolution.resolutions.map { it.code })
        assertEquals(hasFailedResolution, needsResolution.hasFailedResolution)
    }

    /**
     * 取出帳本不能使用的原因
     *
     * @param readiness 帳本不能使用的結果
     * @return 原因與是否有還沒做完的移開
     */
    private fun decodeFailure(readiness: LaunchReadiness): LaunchFailure =
        assertNotNull(LaunchFailure.decode(explanation(readiness)))

    /**
     * 取出交給處置的原因字串
     *
     * @param readiness 帳本不能使用的結果
     * @return 原因字串
     */
    private fun explanation(readiness: LaunchReadiness): String =
        assertIs<LaunchReadiness.NeedsResolution>(readiness).explanation
}
