package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.debugsupport.LedgerQueryTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.FakeBiometricAuthenticator
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedQueryFault
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試 App 鎖定期間還在讀取訂單時，解鎖後總覽仍收到那一次讀取的結果 */
class AppLockLoadFailureTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料而且啟用 App 鎖定的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "AppLockLoadFailureTest")

    /** 訂單的讀取回覆之前等待的關卡 */
    private val readGate = TestGate()

    /** 驗證結果回覆之前等待的關卡 */
    private val unlockGate = TestGate()

    /** 放行還在等待的讀取與驗證，行程才能結束 */
    @AfterTest
    fun tearDown() {
        readGate.release()
        unlockGate.release()
    }

    // spectra-scenario: app-lock / Switching between the lock screen and the content keeps a load in progress
    /** 驗證冷啟動時鎖定期間開始的讀取，解鎖後仍在讀取，失敗時總覽說明原因，不會自己再讀一次 */
    @Test
    fun launch_鎖定期間讀取訂單_解鎖後顯示讀取失敗() {
        // Given
        unlockGate.hold()
        val screen = launch()
        screen.waitForText(LOCKED_TITLE)
        screen.waitUntil { readGate.waitingCount > 0 }

        // When
        unlockGate.release()
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        readGate.release()

        // Then
        assertStaysFailed(screen)
    }

    // spectra-scenario: app-lock / Locking in the background and unlocking keeps a load in progress
    /** 驗證讀取途中進入背景而鎖定，回來解鎖後仍在讀取，失敗時總覽說明原因，不會自己再讀一次 */
    @Test
    fun returnToForeground_讀取訂單時鎖定_解鎖後顯示讀取失敗() {
        // Given
        val screen = launch()
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))

        // When
        app.lockAndUnlock(unlockGate)
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        readGate.release()

        // Then
        assertStaysFailed(screen)
    }

    /**
     * 開啟啟用 App 鎖定的 App，訂單的第一次讀取停在關卡，放行後失敗；再讀一次就會成功
     *
     * @return 操作畫面的物件
     */
    private fun launch(): ScreenDriver {
        readGate.hold()
        val fault = ScriptedQueryFault(LedgerQueryTarget.ORDERS, times = 1, gate = readGate)
        return app.launch(
            SeedProfile.MINIMAL_ORDERS,
            preferences = mapOf(PreferencesCodec.BIOMETRIC_UNLOCK_KEY to true),
            biometric = FakeBiometricAuthenticator(gate = unlockGate),
            faults = LedgerFaults(query = fault),
        )
    }

    /**
     * 確認總覽顯示讀取失敗與重試，而且沒有取消後重讀；重讀會成功，畫面會換成統計
     *
     * @param screen 已經解鎖的畫面
     */
    private fun assertStaysFailed(screen: ScreenDriver) {
        screen.waitForText(R.string.orders_general_message_orders_loaded_try)
        assertTrue(screen.staysHidden(screen.string(R.string.dashboard_overview_label_recent_orders)), "自己再讀了一次")
        assertTrue(screen.isShown(screen.string(R.string.orders_general_message_orders_loaded_try)))
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)))
        assertFalse(screen.isDescribed(screen.string(R.string.common_action_label_loading)), "又回到載入中")
    }

    /** 測試共用的設定 */
    private companion object {

        /** 鎖定畫面的標題 */
        val LOCKED_TITLE = R.string.settings_preference_label_app_locked
    }
}
