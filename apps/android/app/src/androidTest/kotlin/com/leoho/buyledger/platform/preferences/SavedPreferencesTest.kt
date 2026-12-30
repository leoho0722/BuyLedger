package com.leoho.buyledger.platform.preferences

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.platform.biometrics.DeviceBiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.testing.FakeBiometricAuthenticator
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withFakePlatform
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds

/** 測試正式的偏好設定檔在重新啟動 App 之後的內容 */
class SavedPreferencesTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("SavedPreferencesTest")

    /** 偏好設定檔 */
    private val file = installation.directories.userPreferences

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        installation.delete()
    }

    // spectra-scenario: android-app / A preference that was never written
    // spectra-scenario: android-app / A cold start with the app lock enabled
    /** 驗證第一次開啟時沒有 App 鎖定，保存之後重新啟動，工作階段的第一個狀態就是鎖定，畫面只有鎖定畫面 */
    @Test
    fun coldStart_已經啟用App鎖定_第一個狀態就是鎖定() {
        // Given
        val gate = TestGate().apply { hold() }
        val process = installation.start(
            overrides = {
                withFakePlatform(biometric = FakeBiometricAuthenticator(gate = gate), preferences = device.preferences)
            },
        )
        val preferences = process.bindings.device.preferences
        val currencyBeforeSaving = PreferencesCodec(preferences).read().defaultCurrencyCode
        val isLockedBeforeSaving = preferences.boolean(PreferencesCodec.BIOMETRIC_UNLOCK_KEY)
        preferences.setBoolean(PreferencesCodec.BIOMETRIC_UNLOCK_KEY, true)
        waitUntilSaved(PreferencesCodec.BIOMETRIC_UNLOCK_KEY)

        // When
        val restarted = installation.restart()
        val firstState = composeRule.runOnUiThread { restarted.dependencies.session.state.value }
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.waitForText(R.string.settings_preference_label_app_locked)

        // Then
        assertEquals("TWD", currencyBeforeSaving)
        assertFalse(isLockedBeforeSaving)
        assertTrue(firstState.lock.isLocked)
        assertFalse(screen.isShown(screen.string(R.string.dashboard_overview_title_overview)))
    }

    // spectra-scenario: android-app / The app lock when the preferences file cannot be read
    /** 驗證讀不到偏好設定檔時，裝置能驗證才鎖定；設定了螢幕鎖定與沒有設定的裝置各執行一次才涵蓋兩種結果 */
    @Test
    fun coldStart_讀不到檔案_裝置能驗證時鎖定() {
        // Given
        val firstLaunch = installation.start(overrides = { withFakePlatform(preferences = device.preferences) })
        firstLaunch.bindings.device.preferences
            .setString(PreferencesCodec.DEFAULT_CURRENCY_KEY, "JPY")
        waitUntilSaved("JPY")
        assertTrue(file.setReadable(false))

        // When
        val restarted = installation.restart()
        val firstState = composeRule.runOnUiThread { restarted.dependencies.session.state.value }
        assertTrue(file.setReadable(true))

        // Then
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val canAuthenticate = DeviceBiometricAuthenticator(context, ActivityBridge()).isAvailable()
        assertEquals("TWD", PreferencesCodec(restarted.bindings.device.preferences).read().defaultCurrencyCode)
        assertEquals(canAuthenticate, firstState.lock.isLocked)
    }

    /** 驗證偏好設定檔毀損時照常開啟並使用預設值，之後的更改在重新啟動之後仍在 */
    @Test
    fun coldStart_檔案毀損_使用預設值而且之後照常保存() {
        // Given
        checkNotNull(file.parentFile).mkdirs()
        file.writeBytes(ByteArray(64) { 0xFF.toByte() })

        // When
        val process = installation.start(overrides = { withFakePlatform(preferences = device.preferences) })
        val preferences = process.bindings.device.preferences
        val valueFromDamagedFile = preferences.string(PreferencesCodec.DEFAULT_CURRENCY_KEY)
        preferences.setString(PreferencesCodec.DEFAULT_CURRENCY_KEY, "JPY")
        waitUntilSaved("JPY")
        val reopened = installation
            .restart()
            .bindings.device.preferences

        // Then
        assertEquals(null, valueFromDamagedFile)
        assertEquals("JPY", reopened.string(PreferencesCodec.DEFAULT_CURRENCY_KEY))
    }

    /**
     * 等到檔案裡出現一段文字；檔案由執行中的 App 使用，不能再以 DataStore 開啟
     *
     * @param text 鍵名或字串，在檔案裡以原本的文字出現
     */
    private fun waitUntilSaved(text: String): Unit = runBlocking {
        withTimeout(5.seconds) {
            while (!file.exists() || text !in file.readText(Charsets.ISO_8859_1)) delay(20.milliseconds)
        }
    }
}
