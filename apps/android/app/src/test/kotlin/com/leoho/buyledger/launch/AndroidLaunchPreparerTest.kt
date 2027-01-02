@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.launch

import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.IntegrityCheckResult
import com.leoho.buyledger.shared.data.MoveLedgerAsideResult
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.data.UnreadableReason
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import java.io.File
import java.io.IOException
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Instant

/** 測試 Android 的啟動準備，帳本以 [MockLaunchLedger] 代替 */
class AndroidLaunchPreparerTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("launch-preparer").toFile()

    /** 還沒做完的移開 */
    private val moveRecord = LedgerMoveRecord(File(directory, "no_backup/ledger-move.txt"))

    /** 檔案確定毀損 */
    private val damaged = OpenDatabaseResult.Unreadable(UnreadableReason.DAMAGED, IOException())

    /** 這次打不開，檔案沒有被判定毀損 */
    private val notOpened = OpenDatabaseResult.Unreadable(UnreadableReason.NOT_OPENED, IOException())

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
        val ledger = MockLaunchLedger(openResult = OpenDatabaseResult.Missing)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openExisting", "create"), ledger.calls)
    }

    /** 驗證帳本通過檢查之後才清理照片，並回報可以使用 */
    @Test
    fun prepare_帳本完好_檢查後清理照片() = runTest {
        // Given
        val ledger = MockLaunchLedger()

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openExisting", "checkIntegrity", "cleanUpPhotos"), ledger.calls)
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
            LedgerFailure.Reason.DAMAGED,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
        )
        assertEquals(listOf("openExisting"), ledger.calls)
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
            LedgerFailure.Reason.UNREADABLE,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
        )
        assertEquals(listOf("openExisting"), ledger.calls)
    }

    // spectra-scenario: android-app / The database file lost its content but photos remain
    /** 驗證資料庫沒有內容但照片還在時當成毀損，不建立新的帳本也不清理照片 */
    @Test
    fun prepare_資料庫的內容不見_當成毀損而且不建立帳本() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = OpenDatabaseResult.ContentLost)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.DAMAGED,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
        )
        assertEquals(listOf("openExisting"), ledger.calls)
    }

    // spectra-scenario: android-app / Launching with a damaged page
    /** 驗證完整性檢查沒有通過時不回報可以使用，也不清理照片 */
    @Test
    fun prepare_檢查沒有通過_先提供再試一次而且不清理照片() = runTest {
        // Given
        val ledger = MockLaunchLedger(checkResult = IntegrityCheckResult.DAMAGED)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.DAMAGED,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
        )
        assertTrue(readiness.none { it is LaunchReadiness.DataAvailable })
        assertEquals(listOf("openExisting", "checkIntegrity"), ledger.calls)
    }

    /** 驗證完整性檢查沒有執行完時不當成毀損，先提供再試一次，也不清理照片 */
    @Test
    fun prepare_檢查沒有執行完_先提供再試一次() = runTest {
        // Given
        val ledger = MockLaunchLedger(checkResult = IntegrityCheckResult.NOT_COMPLETED)

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.UNREADABLE,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
        )
        assertEquals(listOf("openExisting", "checkIntegrity"), ledger.calls)
    }

    /** 驗證帳本由較新版本寫入時說明原因，不修改帳本 */
    @Test
    fun prepare_帳本的版本較新_說明原因() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = OpenDatabaseResult.NewerSchema(version = 99))

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(readiness.last(), LedgerFailure.Reason.NEWER_SCHEMA, LedgerResolution.MOVE_ASIDE)
        assertEquals(listOf("openExisting"), ledger.calls)
    }

    // spectra-scenario: persistence-failure-recovery / Failure is readable in a release build of the Android app
    /** 驗證打不開、毀損與建立不出帳本各記一則原因與例外型別，不含例外訊息裡的路徑 */
    @Test
    fun prepare_帳本不能使用_記下原因與例外型別而不含路徑() = runTest {
        // Given
        val failure = IOException("/data/user/0/com.leoho.buyledger/databases/BuyLedger-shared.db")
        val ledgers = listOf(
            MockLaunchLedger(openResult = OpenDatabaseResult.Unreadable(UnreadableReason.NOT_OPENED, failure)),
            MockLaunchLedger(openResult = OpenDatabaseResult.Unreadable(UnreadableReason.DAMAGED, failure)),
            MockLaunchLedger(
                openResult = OpenDatabaseResult.Missing,
                createResult = CreateDatabaseResult.Failed(failure),
            ),
            MockLaunchLedger(checkResult = IntegrityCheckResult.DAMAGED),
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
            openResult = OpenDatabaseResult.Missing,
            createResult = CreateDatabaseResult.Failed(IOException()),
        )

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertFailure(readiness.last(), LedgerFailure.Reason.NOT_CREATED, LedgerResolution.RETRY)
    }

    // spectra-scenario: android-app / Confirming the move
    /** 驗證移開之前已經記下目標，做完之後刪除紀錄並回報可以使用 */
    @Test
    fun resolve_確認移開_先記下目標再移開() = runTest {
        // Given
        var recorded: LedgerMove? = null
        val ledger = MockLaunchLedger(openResult = damaged, onMove = { recorded = moveRecord.read() })
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertEquals(LedgerMove("20261224T093015123Z", LedgerFailure.Reason.DAMAGED), recorded)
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
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.DAMAGED,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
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
        ledger.openResult = OpenDatabaseResult.Opened

        // When
        preparer.resolve(LedgerResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openExisting", "openExisting", "checkIntegrity", "cleanUpPhotos"), ledger.calls)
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
        preparer.resolve(LedgerResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.UNREADABLE,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
            hasFailedResolution = true,
        )
    }

    /** 驗證再試一次仍建立不出帳本時標記為沒有做完 */
    @Test
    fun resolve_再試一次仍建立不出帳本_標記為沒有做完() = runTest {
        // Given
        val ledger = MockLaunchLedger(
            openResult = OpenDatabaseResult.Missing,
            createResult = CreateDatabaseResult.Failed(IOException()),
        )
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)

        // When
        preparer.resolve(LedgerResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.NOT_CREATED,
            LedgerResolution.RETRY,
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
        preparer.resolve(LedgerResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.DAMAGED,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
        )
    }

    // spectra-scenario: android-app / The move is interrupted
    /** 驗證啟動時有還沒做完的移開，以同一個目標做完，期間不開啟原本的帳本 */
    @Test
    fun prepare_有還沒做完的移開_先以同一個目標做完() = runTest {
        // Given
        moveRecord.write(LedgerMove("20261223T000000000Z", LedgerFailure.Reason.DAMAGED))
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
            LedgerFailure.Reason.DAMAGED to arrayOf(LedgerResolution.RETRY, LedgerResolution.MOVE_ASIDE),
            LedgerFailure.Reason.NEWER_SCHEMA to arrayOf(LedgerResolution.MOVE_ASIDE),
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
        moveRecord.write(LedgerMove("20261223T000000000Z", LedgerFailure.Reason.DAMAGED))
        val ledger = MockLaunchLedger()

        // When
        val readiness = prepare(makePreparer(ledger))

        // Then
        assertEquals(LaunchReadiness.DataAvailable(LegacyDataState.ABSENT), readiness.last())
        assertEquals(listOf("openExisting", "checkIntegrity", "cleanUpPhotos"), ledger.calls)
        assertNull(moveRecord.read())
        assertEquals(emptyList(), warnings)
    }

    /** 驗證做完之後的紀錄刪不掉時留下記錄，帳本照樣開啟；新的帳本之後毀損時移到新的目標 */
    @Test
    fun prepare_已經做完但紀錄刪不掉_仍開啟帳本() = runTest {
        // Given
        File(movedAsideDirectory, "20261223T000000000Z").mkdirs()
        moveRecord.write(LedgerMove("20261223T000000000Z", LedgerFailure.Reason.DAMAGED))
        val ledger = MockLaunchLedger(openResult = damaged)
        val preparer = makePreparer(ledger)
        setRecordWritable(false)

        // When
        val readiness = prepare(preparer)
        val opened = readiness.last()
        setRecordWritable(true)
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(opened))
        runCurrent()

        // Then
        assertFailure(opened, LedgerFailure.Reason.DAMAGED, LedgerResolution.RETRY, LedgerResolution.MOVE_ASIDE)
        assertEquals(listOf("沒有刪除移開帳本的紀錄", "帳本不能使用：DAMAGED，IOException"), warnings)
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
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        ledger.openResult = OpenDatabaseResult.Opened

        // When
        preparer.resolve(LedgerResolution.RETRY.code, explanation(readiness.last()))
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
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        val hadUnfinishedMove = decodeFailure(readiness.last()).hasUnfinishedMove

        // When
        preparer.resolve(LedgerResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertTrue(hadUnfinishedMove)
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.UNREADABLE,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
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
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        setRecordWritable(false)

        // When
        preparer.resolve(LedgerResolution.RETRY.code, explanation(readiness.last()))
        runCurrent()

        // Then
        assertFailure(
            readiness.last(),
            LedgerFailure.Reason.UNREADABLE,
            LedgerResolution.RETRY,
            LedgerResolution.MOVE_ASIDE,
            hasFailedResolution = true,
        )
        assertTrue(decodeFailure(readiness.last()).hasUnfinishedMove)
        assertEquals(listOf("openExisting", "moveAside"), ledger.calls)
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
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        val failed = assertIs<LaunchReadiness.NeedsResolution>(readiness.last())
        clock.current = Instant.parse("2026-12-24T10:00:00Z")
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, failed.explanation)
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
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(readiness.last()))
        runCurrent()
        val failed = readiness.last()
        preparer.resolve(LedgerResolution.RETRY.code, explanation(failed))
        runCurrent()

        // Then
        assertFailure(failed, LedgerFailure.Reason.NOT_CREATED, LedgerResolution.RETRY, hasFailedResolution = true)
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
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation(readiness.last()))

        // Then
        assertEquals(listOf(File(movedAsideDirectory, "20261224T093015123Z-2")), ledger.moveTargets)
    }

    /** 驗證原因已經改變，或處置沒有列出時不執行 */
    @Test
    fun resolve_原因不同或沒有這個處置_不執行() = runTest {
        // Given
        val ledger = MockLaunchLedger(openResult = OpenDatabaseResult.NewerSchema(version = 99))
        val preparer = makePreparer(ledger)
        val readiness = prepare(preparer)
        val failure = readiness.last()

        // When
        preparer.resolve(LedgerResolution.MOVE_ASIDE.code, explanation = "UNREADABLE")
        preparer.resolve(LedgerResolution.RETRY.code, explanation(failure))
        runCurrent()

        // Then
        assertEquals(listOf("openExisting"), ledger.calls)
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
        movedAsideDirectory = movedAsideDirectory,
        clock = clock,
        ioDispatcher = StandardTestDispatcher(testScheduler),
        logWarning = { warnings += it },
    )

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
        reason: LedgerFailure.Reason,
        vararg resolutions: LedgerResolution,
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
    private fun decodeFailure(readiness: LaunchReadiness): LedgerFailure = LedgerFailure.decode(explanation(readiness))

    /**
     * 取出交給處置的原因字串
     *
     * @param readiness 帳本不能使用的結果
     * @return 原因字串
     */
    private fun explanation(readiness: LaunchReadiness): String =
        assertIs<LaunchReadiness.NeedsResolution>(readiness).explanation
}
