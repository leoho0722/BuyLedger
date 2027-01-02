package com.leoho.buyledger.ui.launch

import android.database.sqlite.SQLiteDatabase
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.launch.LedgerMove
import com.leoho.buyledger.launch.LedgerMoveRecord
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.data.LaunchFailureReason
import com.leoho.buyledger.testing.MockBiometricAuthenticator
import com.leoho.buyledger.testing.MockPreferences
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.convertToFirstVersion
import com.leoho.buyledger.testing.damageDatabasePage
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.overwriteDatabaseHeader
import com.leoho.buyledger.testing.readLedgerVersion
import com.leoho.buyledger.testing.sha256
import com.leoho.buyledger.testing.truncateDatabase
import com.leoho.buyledger.testing.withMockPlatform
import com.leoho.buyledger.ui.app.showCustomers
import kotlinx.coroutines.runBlocking
import org.junit.Rule
import java.io.File
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試帳本不能使用時的畫面，以及重試與移開帳本的流程 */
class LedgerFailureFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("LedgerFailureFlowTest")

    /** 受測的資料庫檔案 */
    private val databaseFile = installation.paths.databaseFile

    /** 目前的畫面 */
    private var screen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        screen?.close()
        installation.delete()
    }

    // spectra-scenario: android-app / Launching with a corrupted database file
    /** 驗證檔頭毀損時顯示失敗畫面，資料庫檔案不變 */
    @Test
    fun launch_檔頭毀損_顯示失敗畫面而且檔案不變() {
        assertFailureScreenKeepsDatabase { it.overwriteDatabaseHeader() }
    }

    // spectra-scenario: android-app / Launching with a damaged page
    /** 驗證檔頭完好但有一頁毀損時，顯示失敗畫面而不是總覽，資料庫檔案不變 */
    @Test
    fun launch_其中一頁毀損_顯示失敗畫面而且檔案不變() {
        assertFailureScreenKeepsDatabase { it.damageDatabasePage("OrderPhoto") }
    }

    // spectra-scenario: persistence-failure-recovery / A damaged ledger of the previous version
    /** 驗證第 1 版的帳本有一頁毀損時顯示失敗畫面，不升級，資料庫檔案不變 */
    @Test
    fun launch_第1版的帳本有一頁毀損_不升級而且檔案不變() {
        assertFailureScreenKeepsDatabase {
            it.convertToFirstVersion()
            it.damageDatabasePage("OrderPhoto")
        }
    }

    // spectra-scenario: persistence-failure-recovery / Launching with a ledger of the previous version
    /** 驗證第 1 版的帳本在啟動時升到第 2 版，仍顯示原本的客戶 */
    @Test
    fun launch_第1版的帳本_升級後顯示原本的帳本() {
        // Given
        createLedger()
        databaseFile.convertToFirstVersion()
        startProcess()

        // When
        val screen = launch()

        // Then
        screen.showCustomers()
        screen.waitForText(CUSTOMER_NAME)
        screen.close()
        this.screen = null
        installation.stop()
        assertEquals(2, databaseFile.readLedgerVersion())
    }

    // spectra-scenario: android-app / Launching with a corrupted database file
    /** 驗證檔案被截斷時顯示失敗畫面，資料庫檔案不變 */
    @Test
    fun launch_檔案被截斷_顯示失敗畫面而且檔案不變() {
        assertFailureScreenKeepsDatabase { it.truncateDatabase() }
    }

    // spectra-scenario: android-app / The database file lost its content but photos remain
    /** 驗證資料庫變成空檔但照片還在時顯示失敗畫面，不建立新的帳本，也不刪除照片 */
    @Test
    fun launch_資料庫變成空檔但有照片_顯示失敗畫面而且保留照片() {
        assertFailureScreenKeepsDatabase { it.writeBytes(ByteArray(0)) }
        assertEquals("photo", File(installation.paths.photosDirectory, PHOTO_NAME).readText())
    }

    /** 驗證第一次建立帳本時中斷，只留下空的檔案時，下次啟動照常建立帳本 */
    @Test
    fun launch_建立帳本時中斷_建立空的帳本() {
        // Given
        installation.paths.databaseDirectory.mkdirs()
        assertTrue(databaseFile.createNewFile(), "測試沒有準備好中斷的狀態")
        startProcess()

        // When
        val screen = launch()

        // Then
        assertShowsEmptyLedger(screen)
    }

    // spectra-scenario: android-app / The ledger was written by a newer version
    /** 驗證檔案由較新版本寫入時重試也打不開，所以只提供移開，而且資料庫檔案不變 */
    @Test
    fun launch_檔案由較新版本寫入_只提供移開而且檔案不變() {
        // Given
        createNewerLedger()
        val originalHash = databaseFile.sha256()
        startProcess()

        // When
        val screen = launch()
        screen.waitForText(R.string.launch_block_label_newer_version_required)

        // Then
        composeRule
            .onNodeWithText(screen.string(R.string.launch_block_button_move_aside))
            .performScrollTo()
            .assertIsDisplayed()
        assertFalse(screen.isShown(screen.string(R.string.common_action_button_retry)), "提供了沒有用的重試")
        assertEquals(originalHash, databaseFile.sha256(), "資料庫檔案改變了")
    }

    // spectra-scenario: android-app / The ledger cannot be opened this time
    /** 驗證系統打不開檔案時先提供重試，不說檔案毀損 */
    @Test
    fun launch_系統打不開檔案_先提供重試() {
        // Given
        createLedger()
        denyReading()
        startProcess()

        // When
        val screen = launch()

        // Then
        screen.waitForText(R.string.launch_block_label_ledger_not_opened)
        val retryTop = topOf(screen.string(R.string.common_action_button_retry))
        val moveTop = topOf(screen.string(R.string.launch_block_button_confirm_move_aside))
        assertTrue(retryTop < moveTop, "移開排在重試的上方")
    }

    // spectra-scenario: android-app / Retrying opens the ledger
    /** 驗證檔案可以讀取之後，重試就顯示原本的客戶 */
    @Test
    fun retry_檔案恢復後_顯示原本的帳本() {
        // Given
        createLedger()
        denyReading()
        startProcess()
        val screen = launch()
        screen.waitForText(R.string.launch_block_label_ledger_not_opened)
        assertTrue(databaseFile.setReadable(true), "測試沒有恢復讀取權限")

        // When
        screen.scrollAndClick(screen.string(R.string.common_action_button_retry))

        // Then
        screen.showCustomers()
        screen.waitForText(CUSTOMER_NAME)
    }

    // spectra-scenario: android-app / Retrying fails again
    /** 驗證重試後仍打不開時說明沒有做完並通知 TalkBack，而且可以再試一次 */
    @Test
    fun retry_仍打不開_說明沒有做完並通知TalkBack() {
        // Given
        createLedger()
        denyReading()
        startProcess()
        val screen = launch()
        screen.waitForText(R.string.launch_block_label_ledger_not_opened)
        val message = screen.string(R.string.launch_block_message_action_unfinished)
        val isShownBeforeRetrying = screen.isShown(message)

        // When
        screen.scrollAndClick(screen.string(R.string.common_action_button_retry))
        screen.waitForText(message)

        // Then
        assertFalse(isShownBeforeRetrying, "還沒重試就說明沒有做完")
        // 窗格的標題在出現時由 TalkBack 朗讀
        composeRule.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, message)).assertIsDisplayed()
        composeRule.onNodeWithText(screen.string(R.string.common_action_button_retry)).assertIsEnabled()
    }

    // spectra-scenario: android-app / Confirming the move
    /** 驗證確認後整份帳本與照片移到同一個目錄，內容不變，之後是空的帳本 */
    @Test
    fun confirmMove_檔頭毀損_整份移開並以空白帳本開始() {
        // Given
        createLedger()
        databaseFile.overwriteDatabaseHeader()
        val originalHash = databaseFile.sha256()
        startProcess()
        val screen = launch()
        screen.waitForText(R.string.launch_block_label_ledger_needs_attention)

        // When
        screen.scrollAndClick(screen.string(R.string.launch_block_button_move_aside))
        screen.waitForText(R.string.launch_block_message_confirm_move_aside_then_empty)
        val isMovedBeforeConfirming = installation.paths.movedAsideDirectory.exists()
        screen.click(screen.string(R.string.launch_block_button_confirm_move_aside))

        // Then
        assertShowsEmptyLedger(screen)
        assertFalse(isMovedBeforeConfirming, "確認之前就移開了")
        assertMovedLedger(name = "20261224T093015000Z", originalHash)
    }

    /** 驗證在確認框按返回鍵等於取消，帳本留在原本的位置，之後仍可以再選移開 */
    @Test
    fun confirmMove_按返回鍵_不移開帳本() {
        // Given
        createLedger()
        databaseFile.overwriteDatabaseHeader()
        val originalHash = databaseFile.sha256()
        startProcess()
        val screen = launch()
        screen.waitForText(R.string.launch_block_label_ledger_needs_attention)
        screen.scrollAndClick(screen.string(R.string.launch_block_button_move_aside))
        screen.waitForText(R.string.launch_block_message_confirm_move_aside_then_empty)

        // When
        screen.goBack()
        screen.waitUntilGone(screen.string(R.string.launch_block_message_confirm_move_aside_then_empty))

        // Then
        assertEquals(originalHash, databaseFile.sha256(), "取消之後帳本改變了")
        assertFalse(installation.paths.movedAsideDirectory.exists(), "取消之後仍移開了帳本")
        screen.scrollAndClick(screen.string(R.string.launch_block_button_move_aside))
        screen.waitForText(R.string.launch_block_message_confirm_move_aside_then_empty)
    }

    // spectra-scenario: app-lock / Protection stays on without a device screen lock
    /** 驗證 App 鎖定開啟而裝置沒有螢幕鎖定時，確認移開只說明要先設定，帳本留在原本的位置 */
    @Test
    fun confirmMove_App鎖定開啟而且沒有螢幕鎖定_不移開帳本並說明() {
        // Given
        createLedger()
        databaseFile.overwriteDatabaseHeader()
        val originalHash = databaseFile.sha256()
        val authenticator = MockBiometricAuthenticator(canAuthenticate = false)
        val screen = launchLockedFailure(authenticator)

        // When
        screen.confirmMove()
        screen.waitForText(R.string.app_lock_message_screen_lock_required)

        // Then
        assertEquals(originalHash, databaseFile.sha256(), "沒有驗證之後帳本改變了")
        assertFalse(installation.paths.movedAsideDirectory.exists(), "沒有驗證仍移開了帳本")
        assertEquals(emptyList(), authenticator.requestedPurposes)
    }

    // spectra-scenario: app-lock / Moving the ledger aside while protection is on
    /** 驗證 App 鎖定開啟時確認移開要先驗證，取消驗證時帳本留在原本的位置並說明 */
    @Test
    fun confirmMove_App鎖定開啟而且取消驗證_不移開帳本() {
        // Given
        createLedger()
        databaseFile.overwriteDatabaseHeader()
        val originalHash = databaseFile.sha256()
        val authenticator = MockBiometricAuthenticator(result = AuthenticationResult.CANCELLED)
        val screen = launchLockedFailure(authenticator)

        // When
        screen.confirmMove()
        screen.waitForText(R.string.settings_preference_message_authentication_not_completed)

        // Then
        assertEquals(originalHash, databaseFile.sha256(), "驗證取消之後帳本改變了")
        assertFalse(installation.paths.movedAsideDirectory.exists(), "驗證取消之後仍移開了帳本")
        assertEquals(List(2) { BiometricAuthenticationPurpose.UNLOCK_APP }, authenticator.requestedPurposes)
    }

    /** 驗證 App 鎖定開啟時，確認移開並通過驗證之後才移開帳本 */
    @Test
    fun confirmMove_App鎖定開啟而且驗證通過_移開帳本() {
        // Given
        createLedger()
        databaseFile.overwriteDatabaseHeader()
        val originalHash = databaseFile.sha256()
        val authenticator = MockBiometricAuthenticator(result = AuthenticationResult.CANCELLED)
        val screen = launchLockedFailure(authenticator)
        authenticator.result = AuthenticationResult.SUCCESS

        // When
        screen.confirmMove()

        // Then
        assertShowsEmptyLedger(screen)
        assertMovedLedger(name = "20261224T093015000Z", originalHash)
        assertEquals(List(2) { BiometricAuthenticationPurpose.UNLOCK_APP }, authenticator.requestedPurposes)
    }

    // spectra-scenario: android-app / The move is interrupted
    /** 驗證記下目標後、改名前中斷時，下次啟動以同一個目標做完 */
    @Test
    fun launch_移開在改名前中斷_以同一個目標做完() {
        // Given
        createLedger()
        databaseFile.overwriteDatabaseHeader()
        val originalHash = databaseFile.sha256()
        recordInterruptedMove()
        startProcess()

        // When
        val screen = launch()

        // Then
        assertShowsEmptyLedger(screen)
        assertMovedLedger(INTERRUPTED_NAME, originalHash)
    }

    // spectra-scenario: android-app / The move is interrupted
    /** 驗證改名後、建立空的帳本前中斷時，下次啟動建立空的帳本，不再移開一次 */
    @Test
    fun launch_移開在改名後中斷_建立空的帳本() {
        // Given
        createLedger()
        databaseFile.overwriteDatabaseHeader()
        val originalHash = databaseFile.sha256()
        recordInterruptedMove()
        moveLedgerDirectory()
        startProcess()

        // When
        val screen = launch()

        // Then
        assertShowsEmptyLedger(screen)
        assertMovedLedger(INTERRUPTED_NAME, originalHash)
    }

    // spectra-scenario: android-app / The directory could not be moved
    /** 驗證目錄移不開時說明下次會接著移開，重試取消移開之後不再說明，帳本留在原本的位置 */
    @Test
    fun retry_目錄移不開_取消移開而且帳本不變() {
        // Given
        createLedger()
        denyReading()
        recordInterruptedMove(LaunchFailureReason.UNREADABLE)
        val movedAsideDirectory = installation.paths.movedAsideDirectory
        assertTrue(movedAsideDirectory.mkdirs() && movedAsideDirectory.setWritable(false), "測試沒有擋下移開")
        startProcess()
        val screen = launch()
        val unfinishedMessage = screen.string(R.string.launch_block_message_move_unfinished_retry)
        screen.waitForText(unfinishedMessage)

        // When
        screen.scrollAndClick(screen.string(R.string.common_action_button_retry))
        screen.waitForText(R.string.launch_block_message_action_unfinished)

        // Then
        assertFalse(screen.isShown(unfinishedMessage), "取消移開之後仍說明會接著移開")
        assertFalse(installation.directories.ledgerMoveRecord.exists(), "沒有刪除紀錄")
        assertTrue(databaseFile.exists(), "帳本離開了原本的位置")
    }

    // spectra-scenario: android-app / The move finished but its record remains
    /** 驗證移開已經做完、只剩紀錄時，下次啟動開啟新的帳本，不再移開一次；這次打不開時和一般的帳本相同，可以重試 */
    @Test
    fun launch_移開做完但紀錄還在_開啟新的帳本() {
        // Given
        createLedger()
        val originalHash = databaseFile.sha256()
        moveLedgerDirectory()
        startProcess().openLedger()
        installation.stop()
        recordInterruptedMove()
        denyReading()
        startProcess()

        // When
        val screen = launch()
        // 重做一次移開時，原因會是沒有建立新的帳本
        screen.waitForText(R.string.launch_block_label_ledger_not_opened)
        assertTrue(databaseFile.setReadable(true), "測試沒有恢復讀取權限")
        screen.scrollAndClick(screen.string(R.string.common_action_button_retry))

        // Then
        assertShowsEmptyLedger(screen)
        assertMovedLedger(INTERRUPTED_NAME, originalHash)
    }

    // spectra-scenario: android-app / The ledger disappears after it was used
    // spectra-scenario: android-app / Starting again when no ledger directory exists
    /** 驗證使用過的帳本連同目錄都不見時說明找不到帳本，確認後才建立空白帳本，不留下移開的目錄 */
    @Test
    fun confirmStartEmpty_使用過的帳本不見了_建立空白帳本() {
        // Given
        createLedger()
        assertTrue(installation.paths.databaseDirectory.deleteRecursively(), "測試沒有刪除帳本")
        startProcess()
        val screen = launch()
        screen.waitForText(R.string.launch_block_label_ledger_missing)
        val wasCreated = databaseFile.exists()

        // When
        screen.scrollAndClick(screen.string(R.string.launch_block_button_start_empty))
        screen.waitForText(R.string.launch_block_message_confirm_start_empty_ledger)
        // 確認框後面的畫面有相同文字的按鈕
        composeRule
            .onNode(
                hasText(screen.string(R.string.launch_block_button_start_empty)) and
                    hasClickAction() and hasAnyAncestor(isDialog()),
            ).performClick()

        // Then
        assertShowsEmptyLedger(screen)
        assertFalse(wasCreated, "確認之前就建立了帳本")
        assertFalse(installation.paths.movedAsideDirectory.exists(), "留下了移開的目錄")
    }

    // spectra-scenario: android-app / The database file is missing but photos remain
    /** 驗證資料庫檔案不見了但照片還在時顯示失敗畫面，不建立新的帳本 */
    @Test
    fun launch_資料庫檔案不見了但有照片_顯示失敗畫面而且不建立帳本() {
        // Given
        createLedger()
        assertTrue(databaseFile.delete(), "測試沒有刪除資料庫檔案")
        startProcess()

        // When
        val screen = launch()

        // Then
        screen.waitForText(R.string.launch_block_label_ledger_needs_attention)
        assertFalse(databaseFile.exists(), "建立了新的帳本")
        assertEquals("photo", File(installation.paths.photosDirectory, PHOTO_NAME).readText())
    }

    /**
     * 毀損帳本再啟動，確認顯示失敗畫面，沒有顯示總覽，而且資料庫檔案不變
     *
     * @param damage 毀損資料庫檔案
     */
    private fun assertFailureScreenKeepsDatabase(damage: (File) -> Unit) {
        // Given
        createLedger()
        damage(databaseFile)
        val originalHash = databaseFile.sha256()
        startProcess()

        // When
        val screen = launch()
        screen.waitForText(R.string.launch_block_label_ledger_needs_attention)

        // Then
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)), "沒有提供重試：${screen.texts}")
        assertFalse(screen.isShown(screen.string(R.string.dashboard_overview_title_overview)))
        assertEquals(originalHash, databaseFile.sha256(), "資料庫檔案改變了")
        assertFalse(installation.paths.movedAsideDirectory.exists(), "沒有確認就移開了")
    }

    /**
     * 確認客戶名單是空的
     *
     * @param screen 開著的畫面
     */
    private fun assertShowsEmptyLedger(screen: ScreenDriver) {
        screen.showCustomers()
        screen.waitForText(R.string.customers_list_label_no_customers)
        assertTrue(databaseFile.exists(), "沒有建立新的資料庫檔案")
    }

    /**
     * 確認只有一份移開的帳本，資料庫與照片都在裡面，而且紀錄已經刪除
     *
     * @param name 目錄的名稱
     * @param originalHash 移開之前資料庫檔案的 SHA-256
     */
    private fun assertMovedLedger(name: String, originalHash: String) {
        val directory = File(installation.paths.movedAsideDirectory, name)
        assertEquals(
            listOf(name),
            installation.paths.movedAsideDirectory
                .list()
                .orEmpty()
                .toList(),
        )
        assertEquals(originalHash, File(directory, databaseFile.name).sha256())
        assertEquals("photo", File(directory, "OrderPhotos/$PHOTO_NAME").readText())
        assertFalse(installation.directories.ledgerMoveRecord.exists(), "沒有刪除紀錄")
    }

    /** 建立有一筆訂單與一張照片的帳本，再結束行程 */
    private fun createLedger() {
        val process = startProcess()
        process.openLedger()
        runBlocking { process.addOrder(id = "order-1", customerName = CUSTOMER_NAME) }
        installation.stop()
        installation.paths.photosDirectory.mkdirs()
        File(installation.paths.photosDirectory, PHOTO_NAME).writeText("photo")
        // 還有 WAL 時，毀損的檔案可能不是最後的內容
        assertFalse(File("${databaseFile.path}-wal").exists(), "關閉之後還有 WAL")
    }

    /** 建立帳本，再把 schema 版本改成比這個版本的 App 新，其他內容不變 */
    private fun createNewerLedger() {
        createLedger()
        // 和 App 相同的模式，關閉時才不會改變日誌模式
        val flags = SQLiteDatabase.OPEN_READWRITE or SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING
        SQLiteDatabase.openDatabase(databaseFile.path, null, flags).use { it.version = NEWER_VERSION }
        // 較新的版本要在檔案裡，不能還在 WAL
        assertFalse(File("${databaseFile.path}-wal").exists(), "關閉之後還有 WAL")
    }

    /**
     * 以平台功能的替身開始行程
     *
     * @return 還沒開始啟動準備的行程
     */
    private fun startProcess(): TestProcess = installation.start(overrides = { withMockPlatform() })

    /** 讓系統打不開資料庫檔案，內容不變 */
    private fun denyReading() {
        assertTrue(databaseFile.setReadable(false), "測試沒有移除讀取權限")
    }

    /** 把帳本的目錄移到中斷時的目標，並刪除開啟過帳本的紀錄；App 移開之前也會先刪除它 */
    private fun moveLedgerDirectory() {
        assertTrue(installation.directories.ledgerOpenedRecord.delete(), "沒有開啟過帳本的紀錄")
        installation.paths.movedAsideDirectory.mkdirs()
        val target = File(installation.paths.movedAsideDirectory, INTERRUPTED_NAME)
        assertTrue(installation.paths.databaseDirectory.renameTo(target), "測試沒有移開帳本")
    }

    /**
     * 記下已經確認、但還沒做完的移開
     *
     * @param reason 移開之前帳本不能使用的原因
     */
    private fun recordInterruptedMove(reason: LaunchFailureReason = LaunchFailureReason.DAMAGED) {
        LedgerMoveRecord(installation.directories.ledgerMoveRecord).write(LedgerMove(INTERRUPTED_NAME, reason))
    }

    /**
     * 開啟 App
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver = composeRule.launchMainActivity().also { screen = it }

    /**
     * 開啟啟用了 App 鎖定的 App，等到帳本失敗畫面出現、開啟時自動要求的驗證做完
     *
     * @param authenticator 本機驗證，開啟時的結果要是沒有通過，帳本才仍鎖著
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launchLockedFailure(authenticator: MockBiometricAuthenticator): ScreenDriver {
        val preferences = MockPreferences(mapOf(PreferencesCodec.APP_LOCK_KEY to true))
        val process = installation.start(
            overrides = { withMockPlatform(biometric = authenticator, preferences = preferences) },
        )
        val screen = launch()
        screen.waitForText(R.string.launch_block_label_ledger_needs_attention)
        screen.waitUntil { process.dependencies.session.state.value.lock.hasFailedAuthentication }
        return screen
    }

    /**
     * 選移開帳本，再於確認框同意
     *
     * @receiver 顯示帳本失敗畫面的物件
     */
    private fun ScreenDriver.confirmMove() {
        scrollAndClick(string(R.string.launch_block_button_move_aside))
        waitForText(R.string.launch_block_label_confirm_move_aside)
        waitForText(R.string.launch_block_message_confirm_move_aside_then_empty)
        click(string(R.string.launch_block_button_confirm_move_aside))
    }

    /**
     * 讀取一段文字在畫面內容中的位置，不受捲動範圍裁切
     *
     * @param text 完整的文字
     * @return 上緣的位置
     */
    private fun topOf(text: String) = composeRule.onNodeWithText(text).getUnclippedBoundsInRoot().top

    /** 測試共用的名稱與版本 */
    private companion object {

        /** 帳本裡唯一的客戶 */
        const val CUSTOMER_NAME = "王小明"

        /** 比這個版本的 App 新的 schema 版本 */
        const val NEWER_VERSION = 1_000

        /** 中斷之前記下的目錄名稱，和 [TestProcess.DEFAULT_NOW] 的時間不同 */
        const val INTERRUPTED_NAME = "20261223T000000000Z"

        /** 照片檔的名稱 */
        const val PHOTO_NAME = "photo.jpg"
    }
}
