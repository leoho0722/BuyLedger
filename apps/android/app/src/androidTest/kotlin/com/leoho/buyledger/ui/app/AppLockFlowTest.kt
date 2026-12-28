package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.testing.FakeBiometricAuthenticator
import com.leoho.buyledger.testing.FakePreferences
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withFakePlatform
import com.leoho.buyledger.ui.navigation.AppCoordinator
import com.leoho.buyledger.ui.navigation.AppTab
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertSame
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試啟用 App 鎖定時，正式的 App 在解鎖前後顯示的內容 */
class AppLockFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("AppLockFlowTest")

    /** 驗證結果回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 不顯示系統畫面的驗證 */
    private val authenticator = FakeBiometricAuthenticator(gate = gate)

    /** 已啟用 App 鎖定的行程 */
    private val process = installation.start(
        overrides = {
            withFakePlatform(
                biometric = authenticator,
                preferences = FakePreferences(mapOf(PreferencesCodec.BIOMETRIC_UNLOCK_KEY to true)),
            )
        },
    )

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        gate.release()
        openedScreen?.close()
        installation.delete()
    }

    /** 驗證冷啟動時先顯示鎖定畫面，沒有任何分頁，驗證通過後才顯示總覽 */
    @Test
    fun launch_已啟用App鎖定_驗證通過後才顯示內容() {
        // Given
        gate.hold()

        // When
        val screen = launch()
        screen.waitForText(LOCKED_TITLE)
        val textsWhileLocked = screen.texts
        gate.release()
        screen.waitUntilGone(screen.string(LOCKED_TITLE))

        // Then
        val overview = screen.string(R.string.dashboard_overview_title_overview)
        assertFalse(overview in textsWhileLocked, "解鎖前看得到內容：$textsWhileLocked")
        assertTrue(screen.isShown(overview))
        assertEquals(1, authenticator.requestedPurposes.size)
    }

    /** 驗證驗證沒有完成時留在鎖定畫面，再試一次通過後顯示總覽 */
    @Test
    fun unlock_第一次驗證失敗_再試一次通過後顯示內容() {
        // Given
        authenticator.result = AuthenticationResult.FAILURE
        val screen = launch()
        screen.waitForText(R.string.settings_preference_message_authentication_completed_please)
        val isContentShown = screen.isShown(screen.string(R.string.dashboard_overview_title_overview))

        // When
        authenticator.result = AuthenticationResult.SUCCESS
        screen.scrollAndClick(screen.string(R.string.app_lock_unlock_fingerprint))

        // Then
        screen.waitForText(R.string.dashboard_overview_title_overview)
        assertFalse(isContentShown, "驗證失敗後看得到內容")
        assertFalse(screen.isShown(screen.string(LOCKED_TITLE)))
    }

    /** 驗證再試一次時先收起上一次的失敗，又沒有完成時重新說明，仍留在鎖定畫面 */
    @Test
    fun unlock_再試一次仍失敗_重新說明而且仍鎖著() {
        // Given
        authenticator.result = AuthenticationResult.FAILURE
        val screen = launch()
        val failure = screen.string(R.string.settings_preference_message_authentication_completed_please)
        screen.waitForText(failure)
        gate.hold()

        // When
        screen.scrollAndClick(screen.string(R.string.app_lock_unlock_fingerprint))
        screen.waitUntilGone(failure)
        gate.release()

        // Then
        screen.waitForText(failure)
        assertTrue(screen.isShown(screen.string(LOCKED_TITLE)))
        assertFalse(screen.isShown(screen.string(R.string.dashboard_overview_title_overview)), "沒有通過卻看得到內容")
        assertEquals(2, authenticator.requestedPurposes.size)
    }

    // spectra-scenario: app-lock / Protection stays on without a device screen lock
    // spectra-scenario: app-lock / Setting a screen lock unlocks after returning
    /** 驗證裝置沒有設定螢幕鎖定時維持鎖定並說明，沒有要求系統驗證；設定好再回到 App 就驗證並顯示內容 */
    @Test
    fun launch_沒有螢幕鎖定_設定後回到App才顯示內容() {
        // Given
        authenticator.isSupported = false
        val screen = launch()
        screen.waitForText(R.string.app_lock_message_screen_lock_required)
        val textsWhileLocked = screen.texts
        val requestsWhileLocked = authenticator.requestedPurposes

        // When
        screen.moveToBackground()
        authenticator.isSupported = true
        screen.returnToForeground()
        val overview = screen.string(R.string.dashboard_overview_title_overview)
        screen.waitForText(overview)

        // Then
        assertFalse(overview in textsWhileLocked, "解鎖前看得到內容：$textsWhileLocked")
        assertEquals(emptyList(), requestsWhileLocked)
        assertEquals(1, authenticator.requestedPurposes.size)
        assertFalse(screen.isShown(screen.string(LOCKED_TITLE)))
    }

    /** 驗證進入背景再回來時鎖定畫面蓋住 sheet，解鎖後回到同一個 sheet，根畫面的 Store 也沒有重建 */
    @Test
    fun returnToForeground_開著sheet_解鎖後回到同一個sheet() {
        // Given
        val screen = launchUnlocked()
        val coordinator = screen.coordinator
        openSheet(screen, coordinator)
        val before = screen.onMain { coordinator.navigation.selectedBackStack.entries }
        val rootStores = screen.onMain { coordinator.rootStores }

        // When
        lockInBackground(screen)
        screen.waitForText(LOCKED_TITLE)
        val textsWhileLocked = screen.texts
        gate.release()
        screen.waitForText(R.string.ai_summary_message_current_lists_product)

        // Then
        val sheetText = screen.string(R.string.ai_summary_message_current_lists_product)
        assertFalse(sheetText in textsWhileLocked, "鎖定時看得到 sheet")
        assertFalse(screen.isShown(screen.string(LOCKED_TITLE)))
        assertEquals(before, screen.onMain { coordinator.navigation.selectedBackStack.entries })
        assertSame(rootStores, screen.onMain { coordinator.rootStores })
    }

    /** 驗證鎖定期間旋轉時仍鎖著，返回操作也不會關閉底下的畫面 */
    @Test
    fun rotate_鎖定期間_仍鎖著而且底下的畫面不變() {
        // Given
        val screen = launchUnlocked()
        val coordinator = screen.coordinator
        openSheet(screen, coordinator)
        val before = screen.onMain { coordinator.navigation.selectedBackStack.entries }
        lockInBackground(screen)
        screen.waitForText(LOCKED_TITLE)

        // When
        screen.rotate()
        screen.waitForText(LOCKED_TITLE)
        val textsAfterRotation = screen.texts
        gate.release()
        screen.waitForText(R.string.ai_summary_message_current_lists_product)

        // Then
        val sheetText = screen.string(R.string.ai_summary_message_current_lists_product)
        assertFalse(sheetText in textsAfterRotation, "旋轉後看得到 sheet")
        assertEquals(before, screen.onMain { coordinator.navigation.selectedBackStack.entries })
    }

    /**
     * 開啟 App，不等內容出現
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver {
        return composeRule.launchMainActivity().also { openedScreen = it }
    }

    /**
     * 開啟 App 並等到驗證通過
     *
     * @return 顯示著總覽的畫面
     */
    private fun launchUnlocked(): ScreenDriver {
        val screen = launch()
        screen.waitForText(R.string.dashboard_overview_title_overview)
        return screen
    }

    /**
     * 在訂單分頁開啟 AI 摘要的 sheet，等到它的內容顯示
     *
     * @param screen 已經解鎖的畫面
     * @param coordinator 正式畫面使用的導覽
     */
    private fun openSheet(screen: ScreenDriver, coordinator: AppCoordinator) {
        screen.onMain {
            coordinator.select(AppTab.ORDERS)
            coordinator.orders.handleList(OrderListOutput.AiSummaryRequested("內容", "anthropic", "claude-haiku-5-5"))
        }
        screen.waitForText(R.string.ai_summary_message_current_lists_product)
    }

    /**
     * 進入背景直到鎖定，再回到前景；驗證停在關卡
     *
     * @param screen 已經解鎖的畫面
     */
    private fun lockInBackground(screen: ScreenDriver) {
        gate.hold()
        screen.moveToBackground()
        screen.waitUntil { process.dependencies.session.state.value.lock.isLocked }
        screen.returnToForeground()
        screen.waitUntil { gate.waitingCount == 1 }
    }

    /** 測試共用的設定 */
    private companion object {

        /** 鎖定畫面的標題 */
        val LOCKED_TITLE = R.string.settings_preference_label_app_locked
    }
}
