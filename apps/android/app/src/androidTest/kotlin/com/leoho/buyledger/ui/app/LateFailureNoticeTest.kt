package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.testing.FakeBiometricAuthenticator
import com.leoho.buyledger.testing.FakePreferences
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.openOrder
import com.leoho.buyledger.testing.withFakePlatform
import com.leoho.buyledger.ui.navigation.AppTab
import com.leoho.buyledger.ui.navigation.TestScreenIntent
import com.leoho.buyledger.ui.navigation.TestScreenReducer
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.runBlocking
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試離開的畫面寫入失敗時，正式的 App 在根畫面告知一次 */
class LateFailureNoticeTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("LateFailureNoticeTest")

    /** 解鎖的結果回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 保存的偏好設定，一開始沒有啟用 App 鎖定 */
    private val preferences = FakePreferences()

    /** 離開的畫面與正式的畫面共用的行程 */
    private lateinit var process: TestProcess

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        gate.release()
        openedScreen?.close()
        installation.delete()
    }

    // spectra-scenario: android-app / One write fails after the screen was left
    /** 驗證寫入失敗時顯示一則通知，看過之後不再顯示 */
    @Test
    fun lateFailure_離開的畫面寫入失敗_顯示一次() {
        // Given
        val screen = launchApp()
        val write = leaveScreenDuringWrite(screen)

        // When
        write.complete(false)
        screen.waitForText(R.string.common_general_label_action_not_finished)
        dismissNotice(screen)

        // Then
        assertTrue(screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished)), "看過之後又顯示一次")
    }

    /** 驗證按返回鍵等於看過，只關閉通知，不離開 App，也不再顯示 */
    @Test
    fun lateFailure_按返回鍵_等於看過() {
        // Given
        val screen = launchApp()
        leaveScreenDuringWrite(screen).complete(false)
        screen.waitForText(R.string.common_general_label_action_not_finished)

        // When
        screen.goBack()
        screen.waitUntilGone(screen.string(R.string.common_general_label_action_not_finished))

        // Then
        assertTrue(screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished)), "看過之後又顯示一次")
        assertTrue(screen.isShown(screen.string(R.string.dashboard_overview_title_overview)), "返回鍵離開了畫面")
    }

    // spectra-scenario: android-app / Two writes fail while a sheet is open
    /** 驗證開著 sheet 時先不顯示，關閉後兩次失敗合併成一則 */
    @Test
    fun lateFailure_開著sheet時失敗兩次_關閉後顯示一則() {
        // Given
        val screen = launchApp()
        openSheet(screen)
        val writes = List(2) { leaveScreenDuringWrite(screen) }

        // When
        writes.forEach { it.complete(false) }
        waitForFailureCount(screen, count = 2)
        val isWaiting = screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished))
        screen.goBack()
        screen.waitForText(R.string.common_general_label_action_not_finished)
        dismissNotice(screen)

        // Then
        assertTrue(isWaiting, "sheet 還開著就顯示通知")
        assertTrue(screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished)), "兩次失敗沒有合併成一則")
    }

    /** 驗證 sheet 開在另一個分頁時也要等它關閉，切換分頁不算關閉 */
    @Test
    fun lateFailure_其他分頁開著sheet_回去關閉後才顯示() {
        // Given
        val screen = launchApp()
        openSheet(screen)
        val coordinator = screen.coordinator
        screen.onMain { coordinator.select(AppTab.DASHBOARD) }
        screen.waitUntilGone(screen.string(R.string.ai_summary_message_current_lists_product))

        // When
        leaveScreenDuringWrite(screen).complete(false)
        waitForFailureCount(screen, count = 1)
        val isWaiting = screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished))
        screen.onMain { coordinator.select(AppTab.ORDERS) }
        screen.waitForText(R.string.ai_summary_message_current_lists_product)
        screen.goBack()

        // Then
        screen.waitForText(R.string.common_general_label_action_not_finished)
        assertTrue(isWaiting, "其他分頁的 sheet 還開著就顯示通知")
    }

    // spectra-scenario: android-app / A write fails while a confirmation is open
    /** 驗證開著刪除的確認框時只看到確認框，關閉後才顯示通知；確認框不在返回堆疊上，由它自己登記 */
    @Test
    fun lateFailure_開著刪除確認框_關閉後才顯示() {
        // Given
        startProcess()
        process.openLedger()
        runBlocking { process.addOrder(ORDER_ID, CUSTOMER_NAME) }
        val screen = openScreen()
        val write = leaveScreenDuringWrite(screen)
        val question = askToDeleteOrder(screen)

        // When
        write.complete(false)
        waitForFailureCount(screen, count = 1)
        val isWaiting = screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished))
        val isAsking = screen.isShown(question)
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(question)

        // Then
        screen.waitForText(R.string.common_general_label_action_not_finished)
        assertTrue(isWaiting, "確認框還開著就顯示通知")
        assertTrue(isAsking, "寫入失敗時確認框消失了")
    }

    // spectra-scenario: android-app / A write fails while the app is locked
    /** 驗證鎖定期間寫入失敗時只看到鎖定畫面，解鎖後才顯示一次通知 */
    @Test
    fun lateFailure_鎖定期間寫入失敗_解鎖後顯示一次() {
        // Given
        val screen = launchAppWithLock()
        val write = leaveScreenDuringWrite(screen)
        lockInBackground(screen)

        // When
        write.complete(false)
        waitForFailureCount(screen, count = 1)
        val isWaiting = screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished))
        val isLocked = screen.isShown(screen.string(LOCKED_TITLE))
        gate.release()
        screen.waitForText(R.string.common_general_label_action_not_finished)
        dismissNotice(screen)

        // Then
        assertTrue(isWaiting, "鎖定期間顯示了通知")
        assertTrue(isLocked, "確認通知沒有出現時，鎖定畫面已經不在")
        assertTrue(screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished)), "看過之後又顯示一次")
    }

    /** 驗證通知顯示時鎖定 App，通知跟著隱藏；使用者還沒看過，所以解鎖後再顯示 */
    @Test
    fun lateFailure_通知顯示時鎖定_隱藏到解鎖後() {
        // Given
        val screen = launchAppWithLock()
        leaveScreenDuringWrite(screen).complete(false)
        screen.waitForText(R.string.common_general_label_action_not_finished)

        // When
        lockInBackground(screen)
        val textsWhileLocked = screen.texts
        gate.release()
        screen.waitUntilGone(screen.string(LOCKED_TITLE))

        // Then
        val notice = screen.string(R.string.common_general_label_action_not_finished)
        assertFalse(notice in textsWhileLocked, "鎖定時看得到通知：$textsWhileLocked")
        screen.waitForText(notice)
    }

    // spectra-scenario: android-app / Another write fails while the notice is shown
    /** 驗證通知顯示期間又失敗時，看過第一則之後再顯示一則 */
    @Test
    fun lateFailure_通知顯示期間又失敗_再顯示一則() {
        // Given
        val screen = launchApp()
        val writes = List(2) { leaveScreenDuringWrite(screen) }
        writes[0].complete(false)
        screen.waitForText(R.string.common_general_label_action_not_finished)

        // When
        writes[1].complete(false)
        waitForFailureCount(screen, count = 2)
        dismissNotice(screen)

        // Then
        screen.waitForText(R.string.common_general_label_action_not_finished)
        dismissNotice(screen)
        assertTrue(screen.staysHidden(screen.string(R.string.common_general_label_action_not_finished)), "兩次失敗顯示了三則通知")
        assertEquals(2L, process.dependencies.session.state.value.lateFailureCount)
    }

    /** 開始行程；之前可以先寫入偏好設定，之後可以先準備帳本，再以 [openScreen] 開啟畫面 */
    private fun startProcess() {
        process = installation.start(
            overrides = {
                withFakePlatform(biometric = FakeBiometricAuthenticator(gate = gate), preferences = preferences)
            },
        )
    }

    /**
     * 開始行程，再開啟 App 並等到顯示總覽
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launchApp(): ScreenDriver {
        startProcess()
        return openScreen()
    }

    /**
     * 開啟 App 並等到顯示總覽
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun openScreen(): ScreenDriver {
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.waitForText(R.string.dashboard_overview_title_overview)
        return screen
    }

    /**
     * 啟用 App 鎖定再開啟 App，等到解鎖後顯示總覽
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launchAppWithLock(): ScreenDriver {
        // 行程開始時就讀取設定，所以要先寫入
        preferences.setBoolean(PreferencesCodec.BIOMETRIC_UNLOCK_KEY, true)
        return launchApp()
    }

    /**
     * 進入背景直到鎖定，再回到前景看到鎖定畫面；解鎖停在關卡
     *
     * @param screen 已經解鎖的畫面
     */
    private fun lockInBackground(screen: ScreenDriver) {
        gate.hold()
        screen.moveToBackground()
        screen.waitUntil { process.dependencies.session.state.value.lock.isLocked }
        screen.returnToForeground()
        screen.waitForText(LOCKED_TITLE)
    }

    /**
     * 開啟唯一一筆訂單的詳情，從更多選單選擇刪除，等到確認框出現
     *
     * @param screen 開著的畫面，帳本裡有 [ORDER_ID]
     * @return 確認框的內容
     */
    private fun askToDeleteOrder(screen: ScreenDriver): String {
        screen.openOrder(ORDER_ID)
        val moreActions = screen.string(R.string.orders_detail_label_more_actions)
        screen.waitForDescription(moreActions)
        screen.clickDescription(moreActions)
        val delete = screen.string(R.string.common_action_button_delete)
        screen.waitForText(delete)
        screen.click(delete)
        val question = screen.string(R.string.orders_detail_message_delete_undone_notice, CUSTOMER_NAME)
        screen.waitForText(question)
        return question
    }

    /**
     * 在訂單分頁開啟 AI 摘要的 sheet，等到它的內容顯示
     *
     * @param screen 開著的畫面
     */
    private fun openSheet(screen: ScreenDriver) {
        val coordinator = screen.coordinator
        screen.onMain {
            coordinator.select(AppTab.ORDERS)
            coordinator.orders.handleList(OrderListOutput.AiSummaryRequested("內容", "anthropic", "claude-haiku-5-5"))
        }
        screen.waitForText(R.string.ai_summary_message_current_lists_product)
    }

    /**
     * 建立一個測試畫面的 Store，在寫入途中關閉；和正式的畫面離開返回堆疊時做的事相同
     *
     * @param screen 開著的畫面
     * @return 決定寫入結果的物件
     */
    private fun leaveScreenDuringWrite(screen: ScreenDriver): CompletableDeferred<Boolean> {
        val result = CompletableDeferred<Boolean>()
        screen.onMain {
            val store = Store(TestScreenReducer(screenIndex = 0, onClosed = {}), process.storeRuntime)
            store.send(TestScreenIntent.WriteRequested(result::await))
            store.close()
        }
        return result
    }

    /**
     * 等到 App 層級的 Store 收到失敗
     *
     * @param screen 開著的畫面
     * @param count 累計的失敗次數
     */
    private fun waitForFailureCount(screen: ScreenDriver, count: Long) {
        screen.waitUntil { process.dependencies.session.state.value.lateFailureCount == count }
    }

    /**
     * 點擊通知的按鈕，等到通知消失
     *
     * @param screen 顯示著通知的畫面
     */
    private fun dismissNotice(screen: ScreenDriver) {
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(screen.string(R.string.common_general_label_action_not_finished))
    }

    /** 測試共用的訂單與標題 */
    private companion object {

        /** 確認框要刪除的訂單 */
        const val ORDER_ID = "order-1"

        /** [ORDER_ID] 的客戶 */
        const val CUSTOMER_NAME = "王小明"

        /** 鎖定畫面的標題 */
        val LOCKED_TITLE = R.string.settings_preference_label_app_locked
    }
}
