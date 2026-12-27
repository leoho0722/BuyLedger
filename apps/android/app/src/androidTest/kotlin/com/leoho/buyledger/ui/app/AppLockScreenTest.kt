package com.leoho.buyledger.ui.app

import android.content.res.Configuration
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.presentation.session.AppLockState
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import io.github.leoho0722.leokit.LKTheme
import java.util.Locale
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import org.junit.Rule

/** 測試鎖定畫面依辨識方式與驗證進度顯示的內容 */
class AppLockScreenTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 目前的鎖定狀態 */
    private var lock by mutableStateOf(makeLock())

    /** 要求解鎖的次數 */
    private var unlockCount = 0

    /** 只有鎖定畫面的 Activity */
    private val host = TestContentHost {
        LKTheme { AppLockScreen(lock, onUnlock = { unlockCount += 1 }) }
    }

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        host.close()
    }

    // spectra-scenario: app-lock / No biometric hardware available
    /** 驗證按鈕說明裝置支援的辨識方式，沒有生物辨識時只寫解鎖 */
    @Test
    fun appLockScreen_每一種辨識方式_按鈕說明不同() {
        // Given
        val screen = launch()
        val titles = mapOf(
            BiometryKind.FINGERPRINT to R.string.app_lock_unlock_fingerprint,
            BiometryKind.FACE to R.string.app_lock_unlock_face,
            BiometryKind.UNAVAILABLE to R.string.settings_preference_label_unlock,
        )

        titles.forEach { (kind, titleId) ->
            // When
            screen.onMain { lock = makeLock(biometryKind = kind) }
            screen.waitForText(titleId)

            // Then
            assertEquals(explanation(screen) + screen.string(titleId), screen.texts)
        }
    }

    // spectra-scenario: app-lock / An Android device with face recognition only
    /** 驗證只有臉部辨識時按鈕指名臉部，兩種語言都不寫 Touch ID 或 Face ID */
    @Test
    fun appLockScreen_只有臉部辨識_按鈕指名臉部() {
        // Given
        val screen = launch()

        // When
        screen.onMain { lock = makeLock(biometryKind = BiometryKind.FACE) }
        screen.waitForText(R.string.app_lock_unlock_face)

        // Then
        composeRule.onNode(hasClickAction()).assertTextEquals(screen.string(R.string.app_lock_unlock_face))
        mapOf("zh-TW" to "臉部", "en" to "Face").forEach { (languageTag, face) ->
            val title = titleOfFaceUnlock(screen, languageTag)
            assertContains(title, face)
            assertFalse("Touch ID" in title || "Face ID" in title, title)
        }
    }

    /** 驗證驗證沒有完成時顯示提示，可以再要求一次 */
    @Test
    fun appLockScreen_驗證沒有完成_顯示提示並可以再試一次() {
        // Given
        val screen = launch()

        // When
        screen.onMain { lock = makeLock(hasFailedAuthentication = true) }
        val messageId = R.string.settings_preference_message_authentication_completed_please
        screen.waitForText(messageId)
        screen.scrollAndClick(screen.string(R.string.app_lock_unlock_fingerprint))

        // Then
        assertEquals(
            explanation(screen) + listOf(messageId, R.string.app_lock_unlock_fingerprint).map { screen.string(it) },
            screen.texts,
        )
        assertEquals(1, screen.onMain { unlockCount })
    }

    // spectra-scenario: app-lock / Protection stays on without a device screen lock
    /** 驗證裝置沒有設定螢幕鎖定時說明要先設定，不請使用者直接再試一次，設定好之後仍可以按解鎖 */
    @Test
    fun appLockScreen_沒有螢幕鎖定_說明要先設定而且仍可以解鎖() {
        // Given
        val screen = launch()

        // When
        screen.onMain { lock = makeLock(hasFailedAuthentication = true, isScreenLockMissing = true) }
        screen.waitForText(R.string.app_lock_message_screen_lock_required)
        screen.scrollAndClick(screen.string(R.string.app_lock_unlock_fingerprint))

        // Then
        val expected = listOf(
            R.string.settings_preference_label_app_locked,
            R.string.app_lock_message_screen_lock_required,
            R.string.app_lock_unlock_fingerprint,
        )
        assertEquals(expected.map { screen.string(it) }, screen.texts)
        assertEquals(1, screen.onMain { unlockCount })
    }

    /** 驗證等待驗證結果期間不能再要求一次 */
    @Test
    fun appLockScreen_正在驗證_按鈕停用() {
        // Given
        launch()
        val button = composeRule.onNode(hasClickAction())
        button.assertIsEnabled()

        // When
        composeRule.runOnUiThread { lock = makeLock(isAuthenticating = true) }

        // Then
        button.assertIsNotEnabled()
    }

    /**
     * 開啟鎖定畫面
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver {
        val screen = host.launch(composeRule).also { openedScreen = it }
        screen.waitForText(R.string.settings_preference_label_app_locked)
        return screen
    }

    /**
     * 鎖定畫面固定顯示的標題與說明
     *
     * @param screen 開著的畫面
     * @return 由上而下的文字
     */
    private fun explanation(screen: ScreenDriver): List<String> = listOf(
        R.string.settings_preference_label_app_locked,
        R.string.settings_preference_message_complete_authentication_continue,
    ).map { screen.string(it) }

    /**
     * 以臉部解鎖的按鈕文字
     *
     * @param screen 開著的畫面
     * @param languageTag 語言代碼，例如 `en`
     * @return 指定語言的文字
     */
    private fun titleOfFaceUnlock(screen: ScreenDriver, languageTag: String): String {
        val activity = screen.activity
        val configuration = Configuration(activity.resources.configuration)
        configuration.setLocale(Locale.forLanguageTag(languageTag))
        return activity.createConfigurationContext(configuration).getString(R.string.app_lock_unlock_face)
    }

    /**
     * 建立鎖住的狀態
     *
     * @param isAuthenticating 是否正在等驗證的結果
     * @param hasFailedAuthentication 上一次驗證是否沒有完成
     * @param isScreenLockMissing 沒有完成是不是因為裝置沒有設定螢幕鎖定
     * @param biometryKind 裝置支援的辨識方式
     * @return 已啟用 App 鎖定而且鎖住的狀態
     */
    private fun makeLock(
        isAuthenticating: Boolean = false,
        hasFailedAuthentication: Boolean = false,
        isScreenLockMissing: Boolean = false,
        biometryKind: BiometryKind = BiometryKind.FINGERPRINT,
    ): AppLockState = AppLockState(
        isEnabled = true,
        isLocked = true,
        isAuthenticating = isAuthenticating,
        hasFailedAuthentication = hasFailedAuthentication,
        isScreenLockMissing = isScreenLockMissing,
        biometryKind = biometryKind,
    )
}
