package com.leoho.buyledger.ui.launch

import androidx.compose.ui.test.assert
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.lifecycle.Lifecycle
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.testing.MockBiometricAuthenticator
import com.leoho.buyledger.testing.MockPreferences
import com.leoho.buyledger.testing.MockTelemetry
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.hasClickLabel
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.openedAddresses
import com.leoho.buyledger.testing.simulateProcessDeath
import com.leoho.buyledger.testing.withMockPlatform
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試第一次開啟時詢問要不要收集紀錄，以及選擇之後的畫面與設定 */
class TelemetryConsentFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("TelemetryConsentFlowTest")

    /** 收集紀錄的開關 */
    private val telemetry = MockTelemetry()

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        installation.delete()
    }

    // spectra-scenario: telemetry-transparency / The first launch asks before anything is collected
    // spectra-scenario: telemetry-transparency / Allowing starts collection at once
    /** 驗證還沒選擇時先顯示同意頁；同意之後顯示總覽、交給平台開始收集，重新啟動後不再詢問 */
    @Test
    fun launch_還沒選擇而且同意_開始收集而且不再詢問() {
        // Given
        val screen = launchUndecided()
        val isOverviewShown = screen.isShown(screen.string(R.string.dashboard_overview_title_overview))
        val consentsBeforeChoosing = telemetry.appliedConsents

        // When
        screen.scrollAndClick(screen.string(R.string.launch_onboarding_button_allow))

        // Then
        screen.waitForText(R.string.dashboard_overview_title_overview)
        screen.waitUntil { telemetry.appliedConsents.isNotEmpty() }
        assertFalse(isOverviewShown, "選擇之前就顯示了總覽")
        assertEquals(emptyList(), consentsBeforeChoosing)
        assertEquals(listOf(TelemetryConsent.GRANTED), telemetry.appliedConsents)

        // When
        installation.simulateProcessDeath(screen)

        // Then
        screen.waitForText(R.string.dashboard_overview_title_overview)
        assertFalse(screen.isShown(screen.string(R.string.launch_onboarding_label_title)))
    }

    /** 驗證旋轉之後仍停在同意頁，按返回離開 App 時不會當成已經選擇 */
    @Test
    fun rotateAndGoBack_還沒選擇_不當成已經選擇() {
        // Given
        val preferences = undecidedPreferences()
        val screen = launchUndecided(preferences)

        // When
        screen.rotate()
        screen.waitForText(R.string.launch_onboarding_label_title)
        val isOverviewShown = screen.isShown(screen.string(R.string.dashboard_overview_title_overview))
        val lifecycle = screen.activity.lifecycle
        screen.goBack()
        screen.waitUntil { !lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED) }

        // Then
        assertFalse(isOverviewShown)
        assertEquals(TelemetryConsent.UNDECIDED, PreferencesCodec(preferences).read().telemetryConsent)
        assertEquals(emptyList(), telemetry.appliedConsents)
    }

    // spectra-scenario: telemetry-transparency / The policy is opened before answering
    /** 驗證還沒選擇時可以開啟隱私權政策，回到 App 後仍停在同意頁，不當成已經選擇 */
    @Test
    fun openPrivacyPolicy_還沒選擇_開啟網頁而且仍在詢問() {
        // Given
        val preferences = undecidedPreferences()
        val screen = launchUndecided(preferences)

        // When
        val addresses = openedAddresses {
            screen.scrollAndClick(screen.string(R.string.settings_preference_label_privacy_policy))
        }
        screen.moveToBackground()
        screen.returnToForeground()

        // Then
        assertEquals(listOf(screen.string(R.string.settings_privacy_policy_url)), addresses)
        screen.waitForText(R.string.launch_onboarding_label_title)
        assertEquals(TelemetryConsent.UNDECIDED, PreferencesCodec(preferences).read().telemetryConsent)
        assertEquals(emptyList(), telemetry.appliedConsents)
    }

    /** 驗證裝置沒有瀏覽器時，點選隱私權政策不會結束 App，仍停在同意頁 */
    @Test
    fun openPrivacyPolicy_裝置沒有瀏覽器_仍停在同意頁() {
        // Given
        val screen = launchUndecided()

        // When
        val addresses = openedAddresses(isBrowserInstalled = false) {
            screen.scrollAndClick(screen.string(R.string.settings_preference_label_privacy_policy))
        }

        // Then
        assertEquals(1, addresses.size)
        assertTrue(screen.isShown(screen.string(R.string.launch_onboarding_label_title)))
    }

    /** 驗證朗讀隱私權政策時，說明點選後會用瀏覽器開啟 */
    @Test
    fun privacyPolicy_朗讀_說明用瀏覽器開啟() {
        // When
        val screen = launchUndecided()

        // Then
        composeRule
            .onNode(hasText(screen.string(R.string.settings_preference_label_privacy_policy)))
            .assert(hasClickLabel(screen.string(R.string.settings_accessibility_open_in_browser)))
    }

    // spectra-scenario: telemetry-transparency / Declining keeps every feature available
    /** 驗證不同意之後顯示總覽，選擇有保存，重新啟動後不再詢問 */
    @Test
    fun launch_還沒選擇而且不同意_顯示總覽而且不再詢問() {
        // Given
        val screen = launchUndecided()

        // When
        screen.scrollAndClick(screen.string(R.string.launch_onboarding_button_decline))
        screen.waitForText(R.string.dashboard_overview_title_overview)
        val restarted = installation.simulateProcessDeath(screen)

        // Then
        val saved = PreferencesCodec(restarted.bindings.device.preferences).read().telemetryConsent
        assertEquals(TelemetryConsent.DENIED, saved)
        assertFalse(TelemetryConsent.GRANTED in telemetry.appliedConsents)
        screen.waitForText(R.string.dashboard_overview_title_overview)
    }

    // spectra-scenario: telemetry-transparency / The app lock comes before the question
    /** 驗證 App 鎖定時先顯示鎖定畫面，解鎖之後才詢問 */
    @Test
    fun launch_App鎖定而且還沒選擇_解鎖之後才詢問() {
        // Given
        val gate = TestGate().apply { hold() }
        installation.start(
            overrides = {
                withMockPlatform(
                    biometric = MockBiometricAuthenticator(gate = gate),
                    preferences = undecidedPreferences(PreferencesCodec.APP_LOCK_KEY to true),
                )
            },
        )
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.waitForText(R.string.settings_preference_label_app_locked)
        val isAskedWhileLocked = screen.isShown(screen.string(R.string.launch_onboarding_label_title))

        // When
        gate.release()

        // Then
        screen.waitForText(R.string.launch_onboarding_label_title)
        assertFalse(isAskedWhileLocked)
    }

    /**
     * 開啟還沒選擇過的 App，等到同意頁出現
     *
     * @param preferences 還沒選擇過的偏好設定；重新啟動時沿用同一份，內容才會留著
     * @return 停在同意頁的物件
     */
    private fun launchUndecided(preferences: MockPreferences = undecidedPreferences()): ScreenDriver {
        installation.start(overrides = { withMockPlatform(preferences = preferences, telemetry = telemetry) })
        return composeRule.launchMainActivity().also {
            openedScreen = it
            it.waitForText(R.string.launch_onboarding_label_title)
        }
    }

    /**
     * 還沒選擇過的偏好設定
     *
     * @param values 另外保存的值
     * @return 只存在記憶體的偏好設定
     */
    private fun undecidedPreferences(vararg values: Pair<String, Any>): MockPreferences {
        val undecided = PreferencesCodec.TELEMETRY_CONSENT_KEY to TelemetryConsent.UNDECIDED.storedValue
        return MockPreferences(mapOf(undecided, *values))
    }
}
