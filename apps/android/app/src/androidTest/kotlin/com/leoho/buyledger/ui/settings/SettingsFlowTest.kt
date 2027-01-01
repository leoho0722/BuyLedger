package com.leoho.buyledger.ui.settings

import android.app.LocaleManager
import android.content.res.Resources
import android.os.Build
import androidx.annotation.StringRes
import androidx.appcompat.app.AppCompatDelegate
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.bridge.AndroidPlatformBindings
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.testing.MockBiometricAuthenticator
import com.leoho.buyledger.testing.MockPreferences
import com.leoho.buyledger.testing.MockTelemetry
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.assertCenteredAtMaxWidth
import com.leoho.buyledger.testing.hasClickLabel
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.openSettings
import com.leoho.buyledger.testing.openedAddresses
import com.leoho.buyledger.testing.simulateProcessDeath
import com.leoho.buyledger.testing.withMockPlatform
import com.leoho.buyledger.testing.withTelemetryDeclined
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currencySearchName
import org.junit.Assume.assumeTrue
import org.junit.Rule
import java.util.Locale
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試從更多分頁開啟的設定：語言、AI 摘要、預設幣別、App 鎖定與內容的寬度 */
class SettingsFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("SettingsFlowTest")

    /** 保存設定的位置 */
    private val preferences = MockPreferences()

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        installation.delete()
    }

    /** 驗證切換 AI 摘要的開關後，離開設定頁再回來仍是新的值 */
    @Test
    fun toggleAISummary_離開設定頁再回來_保留新的值() {
        // Given
        val screen = launchSettings()
        settingToggle(screen, R.string.settings_preference_label_enable_ai_summary).assertIsOff()

        // When
        settingToggle(screen, R.string.settings_preference_label_enable_ai_summary).performScrollTo().performClick()
        screen.clickDescription(screen.string(R.string.action_back))
        screen.openSettings()

        // Then
        settingToggle(screen, R.string.settings_preference_label_enable_ai_summary).assertIsOn()
    }

    // spectra-scenario: telemetry-transparency / Changing the choice in settings applies at once
    /** 驗證已經同意收集紀錄時，在設定頁關閉再開啟，每次都立刻交給平台，而且保存最後的選擇 */
    @Test
    fun toggleTelemetry_關閉再開啟_立刻套用而且保存() {
        // Given
        val telemetry = MockTelemetry()
        preferences.setString(PreferencesCodec.TELEMETRY_CONSENT_KEY, TelemetryConsent.GRANTED.storedValue)
        val screen = launch { withMockPlatform(preferences = preferences, telemetry = telemetry) }
        screen.openSettings()
        val labelId = R.string.settings_preference_label_share_usage_records
        settingToggle(screen, labelId).performScrollTo().assertIsOn()

        // When
        settingToggle(screen, labelId).performClick()
        screen.waitUntil { telemetry.appliedConsents.size == 1 }
        settingToggle(screen, labelId).assertIsOff()
        settingToggle(screen, labelId).performClick()
        screen.waitUntil { telemetry.appliedConsents.size == 2 }

        // Then
        settingToggle(screen, labelId).assertIsOn()
        assertEquals(listOf(TelemetryConsent.DENIED, TelemetryConsent.GRANTED), telemetry.appliedConsents)
        assertEquals(TelemetryConsent.GRANTED, PreferencesCodec(preferences).read().telemetryConsent)
    }

    // spectra-scenario: telemetry-transparency / The policy opens in the language of the app
    /** 驗證從設定頁開啟隱私權政策時，依 App 語言開到對應的段落 */
    @Test
    fun openPrivacyPolicy_正體中文與英文_開到對應的段落() {
        // Given
        val screen = launchWithRealPreferences()
        screen.setAppLanguage("zh-Hant-TW")
        screen.openSettings()

        // When
        val chineseAddresses = openedAddresses { screen.scrollAndClick("隱私權政策") }
        screen.setAppLanguage("en")
        val englishAddresses = openedAddresses { screen.scrollAndClick("Privacy Policy") }

        // Then
        assertEquals(listOf("https://buyledger.leoho.app/privacy"), chineseAddresses)
        assertEquals(listOf("https://buyledger.leoho.app/privacy#en"), englishAddresses)
    }

    /** 驗證朗讀隱私權政策時，說明點選後會用瀏覽器開啟 */
    @Test
    fun privacyPolicy_朗讀_說明用瀏覽器開啟() {
        // Given
        val screen = launchWithRealPreferences()

        // When
        screen.openSettings()

        // Then
        composeRule
            .onNode(hasText(screen.string(R.string.settings_preference_label_privacy_policy)))
            .assert(hasClickLabel(screen.string(R.string.settings_accessibility_open_in_browser)))
    }

    /** 驗證關閉收集紀錄之後旋轉，開關仍是關閉，也不會再交給平台一次 */
    @Test
    fun toggleTelemetry_關閉後旋轉_維持關閉() {
        // Given
        val telemetry = MockTelemetry()
        preferences.setString(PreferencesCodec.TELEMETRY_CONSENT_KEY, TelemetryConsent.GRANTED.storedValue)
        val screen = launch { withMockPlatform(preferences = preferences, telemetry = telemetry) }
        screen.openSettings()
        val labelId = R.string.settings_preference_label_share_usage_records
        settingToggle(screen, labelId).performScrollTo().performClick()
        screen.waitUntil { telemetry.appliedConsents.size == 1 }

        // When
        screen.rotate()
        screen.waitForText(labelId)

        // Then
        settingToggle(screen, labelId).performScrollTo().assertIsOff()
        assertEquals(listOf(TelemetryConsent.DENIED), telemetry.appliedConsents)
    }

    // spectra-scenario: android-app / The first launch on an English device
    /** 驗證裝置使用英文而且沒有選過 App 語言時，設定頁以英文顯示，App 語言也是英文 */
    @Test
    fun launch_英文裝置沒有選過語言_設定頁顯示英文() {
        // Given
        assumeTrue("裝置的語言不是英文", deviceLanguage() == Locale.ENGLISH.language)
        val screen = launchWithRealPreferences()
        assertEquals("", screen.systemAppLanguage(), "裝置上的 App 已經選過語言")

        // When
        screen.openSettings()

        // Then
        screen.waitForText("App Language")
        composeRule.onNode(hasText("App Language") and hasClickAction()).assert(hasText("English"))
    }

    // spectra-scenario: android-app / Changing the app language
    // spectra-scenario: android-app / Restarting on Android 12 after choosing a language
    /** 驗證選擇英文後畫面立刻換成英文，系統的 App 語言也是英文，重新啟動之後仍是英文，而且檔案裡沒有另存一份 */
    @Test
    fun selectLanguage_切換成英文_系統的App語言改變而且重新啟動後保留() {
        // Given
        val screen = launchWithRealPreferences()
        screen.restoreAppLanguageOnClose()
        screen.openSettings()
        if (!screen.isShown("App 語言")) screen.selectLanguage("正體中文")

        // When
        screen.selectLanguage("English")
        screen.waitForText("App Language")
        screen.clickDescription("Back")
        screen.waitForText("Exchange Rates")
        screen.scrollAndClick("Settings")
        screen.waitForText("App Language")
        val isBackInEnglish = screen.isDescribed("Back")
        val isTitleInChinese = screen.isShown("設定")
        val systemLanguage = screen.systemAppLanguage()
        screen.waitUntil { PreferencesCodec.DEFAULT_CURRENCY_KEY in savedPreferences() }
        val restarted = installation.simulateProcessDeath(screen)

        // Then
        assertTrue(isBackInEnglish)
        assertFalse(isTitleInChinese)
        assertEquals("en", systemLanguage)
        assertFalse(PreferencesCodec.LANGUAGE_KEY in savedPreferences(), "語言存了兩份")
        val language = restarted.bindings.device.preferences
            .string(PreferencesCodec.LANGUAGE_KEY)
        assertEquals(PreferredLanguage.ENGLISH.storedValue, language)
    }

    // spectra-scenario: android-app / Changing the language in the system settings
    /** 驗證 App 使用英文時在系統設定改成正體中文，設定頁顯示的 App 語言也跟著改變 */
    @Test
    fun changeSystemAppLanguage_從英文改成正體中文_設定頁顯示正體中文() {
        // Given
        assumeTrue("系統設定沒有個別 App 的語言", Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
        val screen = launchWithRealPreferences()
        screen.setAppLanguage("en")
        screen.openSettings()
        screen.waitForText("App Language")

        // When
        screen.setAppLanguage("zh-Hant-TW")

        // Then
        screen.waitForText("App 語言")
        composeRule.onNode(hasText("App 語言") and hasClickAction()).assert(hasText("正體中文"))
    }

    /** 驗證搜尋並選擇日圓後選擇器關閉，新訂單的預設幣別改變並保存 */
    @Test
    fun selectCurrency_搜尋後選取_預設幣別改變() {
        // Given
        val screen = launchSettings()

        // When
        selectYen(screen)

        // Then
        val rowLabel = screen.string(R.string.orders_general_label_new_order_default)
        val yen = currencyName("JPY", screen.locale)
        composeRule.onNode(hasText(rowLabel) and hasClickAction()).assert(hasText(yen))
        screen.waitUntil { preferences.string(PreferencesCodec.DEFAULT_CURRENCY_KEY) == "JPY" }
    }

    // spectra-scenario: android-app / Writing another preference keeps the language unset
    /** 驗證沒有選過語言時只更改預設幣別，系統的 App 語言仍沒有設定，之後才會繼續跟著裝置的語言 */
    @Test
    fun selectCurrency_沒有選過語言_系統的App語言仍沒有設定() {
        // Given
        val screen = launchWithRealPreferences()
        val languageBefore = screen.systemAppLanguage()
        screen.openSettings()

        // When
        selectYen(screen)
        screen.waitUntil { "JPY" in savedPreferences() }

        // Then
        assertEquals("", languageBefore, "裝置上的 App 已經選過語言")
        assertEquals("", screen.systemAppLanguage())
    }

    /** 驗證通過驗證之後才開啟 App 鎖定並保存 */
    @Test
    fun toggleAppLock_通過驗證_開啟並保存() {
        // Given
        val authenticator = MockBiometricAuthenticator()
        val screen = launchSettings(authenticator)

        // When
        settingToggle(screen, R.string.app_lock_unlock_fingerprint).performScrollTo().performClick()
        screen.waitUntil { preferences.boolean(PreferencesCodec.APP_LOCK_KEY) }

        // Then
        settingToggle(screen, R.string.app_lock_unlock_fingerprint).assertIsOn()
        assertEquals(1, authenticator.requestedPurposes.size)
    }

    /** 驗證沒有通過驗證時說明原因，關閉說明後 App 鎖定仍是關閉 */
    @Test
    fun toggleAppLock_沒有通過驗證_說明原因而且維持關閉() {
        // Given
        val screen = launchSettings(MockBiometricAuthenticator(result = AuthenticationResult.CANCELLED))

        // When
        settingToggle(screen, R.string.app_lock_unlock_fingerprint).performScrollTo().performClick()

        // Then
        assertAppLockStaysOff(
            screen = screen,
            messageId = R.string.settings_preference_message_authentication_failed_cancelled,
            toggleId = R.string.app_lock_unlock_fingerprint,
        )
    }

    /** 驗證裝置不能驗證時說明原因，而且開關的名稱沒有指名生物辨識 */
    @Test
    fun toggleAppLock_裝置不能驗證_說明原因而且維持關閉() {
        // Given
        val screen = launchSettings(MockBiometricAuthenticator(BiometryKind.UNAVAILABLE, canAuthenticate = false))

        // When
        settingToggle(screen, R.string.settings_preference_label_unlock).performScrollTo().performClick()

        // Then
        assertAppLockStaysOff(
            screen = screen,
            messageId = R.string.settings_app_lock_message_no_screen_lock,
            toggleId = R.string.settings_preference_label_unlock,
        )
    }

    // spectra-scenario: android-app / No migration entry on Android
    /** 驗證設定頁沒有資料遷移的入口 */
    @Test
    fun launch_顯示設定頁_沒有資料遷移的入口() {
        // When
        val screen = launchSettings()

        // Then
        val migrationTexts = screen.texts.filter { "遷移" in it || it.contains("migration", ignoreCase = true) }
        assertEquals(emptyList(), migrationTexts)
    }

    /** 驗證視窗比內容的最大寬度還寬時，設定的列限制寬度，而且在畫面中間 */
    @Test
    fun rotate_橫向比內容寬_限制寬度並置中() {
        // Given
        val screen = launchSettings()
        val rowLabel = screen.string(R.string.orders_general_label_new_order_default)

        // When
        screen.rotate()
        screen.waitForText(rowLabel)
        val row = composeRule.onNode(hasText(rowLabel) and hasClickAction()).performScrollTo()

        // Then
        screen.assertCenteredAtMaxWidth(row.fetchSemanticsNode().boundsInWindow)
    }

    /**
     * 開啟 App 的設定
     *
     * @param authenticator 本機驗證
     * @return 顯示著設定的畫面，測試結束時關閉
     */
    private fun launchSettings(
        authenticator: MockBiometricAuthenticator = MockBiometricAuthenticator(),
    ): ScreenDriver {
        val screen = launch { withMockPlatform(biometric = authenticator, preferences = preferences) }
        screen.openSettings()
        return screen
    }

    /**
     * 以正式的偏好設定開啟 App；替身不會更改系統的 App 語言，也不會存檔
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launchWithRealPreferences(): ScreenDriver =
        launch { withMockPlatform(preferences = device.preferences.withTelemetryDeclined()) }

    /**
     * 搜尋日圓並選為預設幣別，等到選擇器關閉
     *
     * @param screen 顯示著設定的畫面
     */
    private fun selectYen(screen: ScreenDriver) {
        val pickerTitle = screen.string(R.string.settings_preference_label_select_default_currency)
        screen.scrollAndClick(screen.string(R.string.orders_general_label_new_order_default))
        screen.waitForText(pickerTitle)
        // 少一個字，才不會和選項的文字相同
        val query = currencySearchName("JPY", screen.locale).dropLast(1)
        screen.type(screen.string(R.string.common_action_action_search), query)
        screen.waitUntilGone(currencyName("USD", screen.locale))
        screen.revealAndClick(currencyName("JPY", screen.locale))
        screen.waitUntilGone(pickerTitle)
    }

    /**
     * 已經存檔的偏好設定；檔案由執行中的 App 使用，不能再以 DataStore 開啟，所以只檢查裡面有沒有一段文字
     *
     * @return 檔案的內容，鍵名與字串以原本的文字出現；還沒存檔時是空的
     */
    private fun savedPreferences(): String = installation.directories.userPreferences
        .takeIf { it.exists() }
        ?.readText(Charsets.ISO_8859_1)
        .orEmpty()

    /**
     * 在設定頁選擇另一種 App 語言，等到畫面以新的語言重建
     *
     * @receiver 顯示著設定的畫面
     * @param name 語言的名稱，每一種語言都以自己的文字顯示
     */
    private fun ScreenDriver.selectLanguage(name: String) {
        scrollAndClick(string(R.string.orders_detail_label_app_language))
        recreating { click(name) }
    }

    /**
     * 裝置設定裡的第一個語言，和 App 顯示的語言無關
     *
     * @return 語言代碼，例如 `en`
     */
    private fun deviceLanguage(): String {
        val locales = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val context = InstrumentationRegistry.getInstrumentation().targetContext
            context.getSystemService(LocaleManager::class.java).systemLocales
        } else {
            Resources.getSystem().configuration.locales
        }
        return locales[0].language
    }

    /**
     * 系統保存的 App 語言
     *
     * @receiver 開著的 App
     * @return 語言代碼；沒有選過時是空的
     */
    private fun ScreenDriver.systemAppLanguage(): String =
        onMain { AppCompatDelegate.getApplicationLocales().toLanguageTags() }

    /**
     * 開啟 App，等到顯示分頁
     *
     * @param replacePlatform 換掉正式的平台功能
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(replacePlatform: AndroidPlatformBindings.() -> AndroidPlatformBindings): ScreenDriver {
        installation.start(overrides = { replacePlatform() })
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.waitForText(R.string.dashboard_overview_title_overview)
        return screen
    }

    /**
     * 找出一個開關
     *
     * @param screen 顯示著設定的畫面
     * @param labelId 開關的名稱
     * @return 唯一的開關
     */
    private fun settingToggle(screen: ScreenDriver, @StringRes labelId: Int): SemanticsNodeInteraction =
        composeRule.onNode(isToggleable() and hasText(screen.string(labelId)))

    /**
     * 確認顯示了沒有啟用的原因，關閉說明之後開關仍是關閉
     *
     * @param screen 剛點過開關的畫面
     * @param messageId 沒有啟用的原因
     * @param toggleId 開關的名稱
     */
    private fun assertAppLockStaysOff(
        screen: ScreenDriver,
        @StringRes messageId: Int,
        @StringRes toggleId: Int,
    ) {
        val title = screen.string(R.string.settings_preference_label_unable_enable_app)
        screen.waitForText(title)
        screen.waitForText(messageId)
        screen.click(screen.string(R.string.common_action_label_close))
        screen.waitUntilGone(title)
        settingToggle(screen, toggleId).assertIsOff()
        assertFalse(preferences.boolean(PreferencesCodec.APP_LOCK_KEY))
    }
}
