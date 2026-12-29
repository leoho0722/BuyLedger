package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.testing.FakeBiometricAuthenticator
import com.leoho.buyledger.testing.FakePreferences
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withFakePlatform
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertTrue

/** 測試進入 App 之前的畫面都點得到、朗讀得出名稱，字級兩倍時說明與按鈕也看得完整 */
class LaunchAccessibilityTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("LaunchAccessibilityTest")

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        installation.delete()
    }

    /** 驗證驗證沒有完成的鎖定畫面，每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_App鎖定_夠大而且有名稱() {
        // When
        val screen = launchLocked()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證帳本打不開的畫面，每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_帳本打不開_夠大而且有名稱() {
        // When
        val screen = launchWithUnreadableLedger()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證同意頁的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_同意頁_夠大而且有名稱() {
        // When
        val screen = launchUndecided()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證設定重設說明的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_設定重設說明_夠大而且有名稱() {
        // When
        val screen = launchWithSettingsReset()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證字級兩倍時，鎖定畫面的標題、失敗的原因與解鎖按鈕都捲動得到而且沒有被截斷 */
    @Test
    fun layout_App鎖定字級兩倍_狀態與按鈕沒有被截斷() {
        // Given
        val screen = launchLocked()

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.settings_preference_message_authentication_completed_please)

        // Then
        listOf(
            R.string.settings_preference_label_app_locked,
            R.string.settings_preference_message_authentication_completed_please,
            R.string.app_lock_unlock_fingerprint,
        ).forEach { screen.assertNotTruncated(screen.string(it)) }
    }

    /** 驗證字級兩倍時，帳本打不開的標題、重試與移開帳本都捲動得到而且沒有被截斷 */
    @Test
    fun layout_帳本打不開字級兩倍_標題與按鈕沒有被截斷() {
        // Given
        val screen = launchWithUnreadableLedger()

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.ledger_failure_move_action)

        // Then
        listOf(
            R.string.common_general_label_unable_open_data,
            R.string.common_action_button_retry,
            R.string.ledger_failure_move_action,
        ).forEach { screen.assertNotTruncated(screen.string(it)) }
    }

    /** 驗證字級兩倍時，同意頁的標題、說明、隱私權政策與兩個選擇都捲動得到而且沒有被截斷 */
    @Test
    fun layout_同意頁字級兩倍_說明與按鈕沒有被截斷() {
        // Given
        val screen = launchUndecided()

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.launch_onboarding_label_title)

        // Then
        listOf(
            R.string.launch_onboarding_label_title,
            R.string.launch_onboarding_message_purpose,
            R.string.launch_onboarding_message_not_included,
            R.string.launch_onboarding_message_optional,
            R.string.settings_preference_label_privacy_policy,
            R.string.launch_onboarding_button_allow,
            R.string.launch_onboarding_button_decline,
        ).forEach { screen.assertNotTruncated(screen.string(it)) }
    }

    /** 驗證字級兩倍時，設定重設的標題、說明與按鈕都捲動得到而且沒有被截斷 */
    @Test
    fun layout_設定重設說明字級兩倍_說明與按鈕沒有被截斷() {
        // Given
        val screen = launchWithSettingsReset()

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.settings_reset_title)

        // Then
        listOf(
            R.string.settings_reset_title,
            R.string.settings_reset_message,
            R.string.settings_reset_message_app_lock,
            R.string.settings_reset_action,
        ).forEach { screen.assertNotTruncated(screen.string(it)) }
    }

    /**
     * 開啟還沒選擇要不要收集紀錄的 App
     *
     * @return 停在同意頁的物件
     */
    private fun launchUndecided(): ScreenDriver {
        val undecided = mapOf(PreferencesCodec.TELEMETRY_CONSENT_KEY to TelemetryConsent.UNDECIDED.storedValue)
        installation.start(overrides = { withFakePlatform(preferences = FakePreferences(undecided)) })
        return launch().also { it.waitForText(R.string.launch_onboarding_label_title) }
    }

    /**
     * 開啟偏好設定曾經恢復成預設值、使用者還不知道的 App
     *
     * @return 停在設定重設說明的物件
     */
    private fun launchWithSettingsReset(): ScreenDriver {
        val record = installation.directories.settingsResetRecord
        checkNotNull(record.parentFile).mkdirs()
        assertTrue(record.createNewFile(), "測試沒有建立紀錄")
        installation.start(overrides = { withFakePlatform() })
        return launch().also { it.waitForText(R.string.settings_reset_title) }
    }

    /**
     * 開啟已啟用 App 鎖定的 App，等到第一次驗證失敗
     *
     * @return 停在鎖定畫面的物件
     */
    private fun launchLocked(): ScreenDriver {
        installation.start(
            overrides = {
                withFakePlatform(
                    biometric = FakeBiometricAuthenticator(result = AuthenticationResult.FAILURE),
                    preferences = FakePreferences(mapOf(PreferencesCodec.BIOMETRIC_UNLOCK_KEY to true)),
                )
            },
        )
        return launch().also {
            it.waitForText(R.string.settings_preference_message_authentication_completed_please)
        }
    }

    /**
     * 建立帳本之後移除讀取權限，再開啟 App；這時可以重試，也可以移開帳本
     *
     * @return 停在失敗畫面的物件
     */
    private fun launchWithUnreadableLedger(): ScreenDriver {
        installation.start(overrides = { withFakePlatform() }).openLedger()
        installation.stop()
        assertTrue(installation.paths.databaseFile.setReadable(false), "測試沒有移除讀取權限")
        installation.start(overrides = { withFakePlatform() })
        return launch().also { it.waitForText(R.string.ledger_failure_move_action) }
    }

    /**
     * 開啟 App
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver = composeRule.launchMainActivity().also { openedScreen = it }
}
