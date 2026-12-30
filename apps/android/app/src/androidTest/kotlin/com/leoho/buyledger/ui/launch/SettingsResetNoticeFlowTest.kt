package com.leoho.buyledger.ui.launch

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.lifecycle.Lifecycle
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.testing.FakePreferences
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.restartProcess
import com.leoho.buyledger.testing.withFakePlatform
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds

/** 測試偏好設定檔毀損之後，先說明設定已經恢復預設值，看過之後才繼續 */
class SettingsResetNoticeFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("SettingsResetNoticeFlowTest")

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 放入毀損的偏好設定檔 */
    @BeforeTest
    fun damagePreferences() {
        val file = installation.directories.userPreferences
        checkNotNull(file.parentFile).mkdirs()
        file.writeBytes(ByteArray(64) { 0xFF.toByte() })
    }

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        installation.delete()
    }

    // spectra-scenario: android-app / Launching with a damaged preferences file
    /** 驗證先顯示說明，看過之後才詢問要不要收集紀錄，重新啟動之後不再說明 */
    @Test
    fun launch_偏好設定檔毀損_看過說明之後不再顯示() {
        // Given
        val screen = launch()
        screen.waitForText(R.string.settings_reset_title)
        val isAskedBeforeNotice = screen.isShown(screen.string(R.string.launch_onboarding_label_title))

        // When
        screen.scrollAndClick(screen.string(R.string.settings_reset_action))
        screen.waitForText(R.string.launch_onboarding_label_title)
        screen.waitUntil { !installation.directories.settingsResetRecord.exists() }
        installation.restartProcess(screen)

        // Then
        screen.waitForText(R.string.launch_onboarding_label_title)
        assertFalse(isAskedBeforeNotice)
        assertFalse(screen.isShown(screen.string(R.string.settings_reset_title)))
    }

    // spectra-scenario: android-app / Launching with a damaged preferences file
    /** 驗證開啟 App 鎖定而且不同意收集紀錄之後設定檔毀損：直接看到說明，鎖定關閉，不再詢問，訂單沒有改變 */
    @Test
    fun launch_鎖定開啟後偏好設定檔毀損_鎖定關閉而且選擇與訂單不變() {
        // Given
        installation.directories.userPreferences.delete()
        val healthy = startWithRealPreferences()
        healthy.openLedger()
        runBlocking { healthy.addOrder(id = "order-1", customerName = "王小明") }
        // 只寫入這兩項；寫入全部的設定會連裝置上的 App 語言一起更改
        healthy.bindings.device.preferences.run {
            setBoolean(PreferencesCodec.BIOMETRIC_UNLOCK_KEY, true)
            setString(PreferencesCodec.TELEMETRY_CONSENT_KEY, TelemetryConsent.DENIED.storedValue)
        }
        waitUntilLockIsSaved()
        installation.stop()
        damagePreferences()

        // When
        val process = startWithRealPreferences()
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.waitForText(R.string.settings_reset_title)
        val isLockExplained = screen.isShown(screen.string(R.string.settings_reset_message_app_lock))
        screen.scrollAndClick(screen.string(R.string.settings_reset_action))
        screen.waitForText(R.string.dashboard_overview_title_overview)

        // Then
        val preferences = PreferencesCodec(process.bindings.device.preferences).read()
        assertTrue(isLockExplained)
        assertFalse(preferences.isBiometricUnlockEnabled)
        assertEquals(TelemetryConsent.DENIED, preferences.telemetryConsent)
        assertEquals(setOf("order-1"), runBlocking { process.orderIds() })
    }

    // spectra-scenario: android-app / The app lock is on again before the notice appears
    /** 驗證說明到下次開啟才出現，而使用者已經再開啟 App 鎖定時，解鎖之後的說明不寫鎖定已關閉 */
    @Test
    fun launch_App鎖定已經再次開啟_說明不寫鎖定已關閉() {
        // Given
        assertTrue(installation.directories.settingsResetRecord.createNewFile(), "測試沒有建立紀錄")
        val locked = mapOf(PreferencesCodec.BIOMETRIC_UNLOCK_KEY to true)
        installation.start(overrides = { withFakePlatform(preferences = FakePreferences(locked)) })

        // When
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.waitForText(R.string.settings_reset_title)

        // Then
        assertTrue(screen.isShown(screen.string(R.string.settings_reset_message)))
        assertFalse(screen.isShown(screen.string(R.string.settings_reset_message_app_lock)))
    }

    /** 驗證帳本同時打不開時先顯示帳本的畫面，帳本恢復之後才說明設定已經重設 */
    @Test
    fun launch_帳本也打不開_先顯示帳本的畫面才說明() {
        // Given
        installation.directories.userPreferences.delete()
        startWithRealPreferences().openLedger()
        installation.stop()
        damagePreferences()
        val databaseFile = installation.paths.databaseFile
        assertTrue(databaseFile.setReadable(false), "測試沒有移除讀取權限")

        // When
        val screen = launch()
        screen.waitForText(R.string.ledger_failure_unreadable)
        val isNoticeShownFirst = screen.isShown(screen.string(R.string.settings_reset_title))
        assertTrue(databaseFile.setReadable(true), "測試沒有恢復讀取權限")
        screen.scrollAndClick(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText(R.string.settings_reset_title)
        assertFalse(isNoticeShownFirst)
    }

    /** 驗證旋轉之後仍顯示說明，按返回離開 App 時不會當成已經看過 */
    @Test
    fun rotateAndGoBack_還沒看過說明_不當成已經看過() {
        // Given
        val screen = launch()
        screen.waitForText(R.string.settings_reset_title)

        // When
        screen.rotate()
        screen.waitForText(R.string.settings_reset_title)
        val lifecycle = screen.activity.lifecycle
        screen.goBack()
        screen.waitUntil { !lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED) }

        // Then
        assertTrue(installation.directories.settingsResetRecord.exists())
    }

    // spectra-scenario: android-app / The process ends before the settings reset notice is acknowledged
    /** 驗證還沒看過說明就結束時，下次開啟再顯示一次 */
    @Test
    fun launch_還沒看過說明就結束_下次再顯示() {
        // Given
        val screen = launch()
        screen.waitForText(R.string.settings_reset_title)

        // When
        val restarted = installation.restartProcess(screen)

        // Then
        assertTrue(restarted.dependencies.settingsResetNotice.isNeeded.value)
        screen.waitForText(R.string.settings_reset_title)
    }

    /**
     * 以正式的偏好設定檔開啟 App
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver {
        startWithRealPreferences()
        return composeRule.launchMainActivity().also { openedScreen = it }
    }

    /** 等 App 鎖定寫進檔案；偏好設定在背景存檔，太早結束行程就沒有保存 */
    private fun waitUntilLockIsSaved() = runBlocking {
        val file = installation.directories.userPreferences
        withTimeout(10.seconds) {
            while (!file.exists() || PreferencesCodec.BIOMETRIC_UNLOCK_KEY !in file.readText()) delay(20.milliseconds)
        }
    }

    /**
     * 以正式的偏好設定檔開始一個行程
     *
     * @return 還沒顯示畫面的行程
     */
    private fun startWithRealPreferences(): TestProcess =
        installation.start(overrides = { withFakePlatform(preferences = device.preferences) })
}
