@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchResolutionOption
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 App 層級 Store 提供的介面語言，以及要先解鎖才看得到的復原畫面 */
class AppSessionStoreTest {

    /** 受測 Store 的依賴 */
    private val fixture = AppSessionFixture()

    /** 舊版資料已經退役時的處置畫面 */
    private val recovery = blocked(
        startEmptyOption,
        importRetiredOption,
        explanation = "legacyStoreRetired",
        hidesContentWhileLocked = true,
    )

    // spectra-scenario: app-localization / First launch uses Traditional Chinese
    /** 驗證沒有保存語言或保存未知的值時，第一個狀態是正體中文 */
    @Test
    fun makeAppSessionStore_語言缺值或未知_第一個狀態是正體中文() = runTest {
        for (stored in listOf(null, "", "french")) {
            // Given
            val fixture = AppSessionFixture()
            if (stored != null) fixture.storage.setString(PreferencesCodec.LANGUAGE_KEY, stored)

            // When
            val store = fixture.openStore(this)
            val language = store.state.value.language
            store.close()
            testScheduler.runCurrent()

            // Then
            assertEquals(PreferredLanguage.TRADITIONAL_CHINESE, language, "保存的值：$stored")
        }
    }

    // spectra-scenario: app-localization / Relaunch restores English
    /** 驗證第一個狀態就是保存的語言，資料可用之前的畫面也用得到 */
    @Test
    fun makeAppSessionStore_保存過英文_第一個狀態就是英文() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given
        PreferencesCodec(fixture.storage).write(Preferences.defaults.copy(language = PreferredLanguage.ENGLISH))

        // When
        val store = fixture.openStore(this)
        val language = store.state.value.language
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(PreferredLanguage.ENGLISH, language)
    }

    /** 驗證設定頁改了語言之後狀態跟著改變，其他偏好改變時不變 */
    @Test
    fun send_改變語言_換成新的語言() = fixture.test {
        // Given
        send(Started)

        // When
        fixture.repository.update { it.copy(defaultCurrencyCode = "JPY") }
        fixture.repository.update { it.copy(language = PreferredLanguage.ENGLISH) }

        // Then
        receive(LanguageChanged(PreferredLanguage.ENGLISH)) { copy(language = PreferredLanguage.ENGLISH) }
    }

    // spectra-scenario: primary-store-switch / The app lock comes first
    /** 驗證鎖定時先蓋住復原畫面，解鎖之後才看得到，而且不會自動執行任何處置 */
    @Test
    fun send_復原畫面鎖定中_解鎖後才看得到() = fixture.test(isProtected = true) {
        // Given
        startBlocked(fixture, recovery)

        // When
        activate(fixture) { whileAuthenticating().also { assertTrue(it.showsLockScreen) } }

        // Then
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked().also { assertFalse(it.showsLockScreen) } }
        assertEquals(emptyList(), fixture.preparer.resolutions)
    }

    /** 驗證沒有說明帳本內容的處置畫面在鎖定時不蓋住，使用者才知道發生什麼事 */
    @Test
    fun showsLockScreen_一般的處置畫面鎖定中_不蓋住() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given
        fixture.saveProtection(true)
        fixture.preparer.current = blocked(retryOption)

        // When
        val store = fixture.openStore(this)
        val state = store.state.value
        store.close()
        testScheduler.runCurrent()

        // Then
        assertTrue(state.lock.isLocked)
        assertFalse(state.showsLockScreen)
    }

    /** 驗證復原畫面進入背景時收起確認訊息，它寫著舊版資料截至的日期 */
    @Test
    fun send_復原畫面開著確認訊息時進入背景_收起並鎖定() = fixture.test(isProtected = true) {
        // Given
        startBlocked(fixture, recovery)
        activate(fixture) { whileAuthenticating() }
        receive(UnlockFinished(AuthenticationResult.SUCCESS)) { unlocked() }
        send(AppSessionIntent.ResolutionSelected(importRetiredOption.code)) {
            prompting { copy(confirmation = importRetiredOption) }
        }

        // When / Then
        send(AppSessionIntent.ScenePhaseChanged(SessionScenePhase.BACKGROUND)) {
            copy(lock = lock.copy(isLocked = true)).prompting { copy(confirmation = null) }
        }
    }

    /**
     * 驗證選擇以空白帳本開始，確認之後才執行，做完顯示主內容
     *
     * @return 測試的執行結果
     */
    @Test
    fun send_以空白帳本開始_確認後執行並顯示主內容(): TestResult = runConfirmedRecovery(startEmptyOption)

    /**
     * 驗證選擇再匯入舊版資料，確認之後才執行，做完顯示主內容
     *
     * @return 測試的執行結果
     */
    @Test
    fun send_再匯入舊版資料_確認後執行並顯示主內容(): TestResult = runConfirmedRecovery(importRetiredOption)

    /**
     * 選擇復原畫面的一個處置並同意，確認它只執行一次
     *
     * @param option 要選擇的處置
     * @return 測試的結果
     */
    private fun runConfirmedRecovery(option: LaunchResolutionOption): TestResult = fixture.test {
        // Given
        val available = LaunchReadiness.DataAvailable(LegacyDataState.IMPORTED)
        fixture.preparer.whileResolving = { fixture.preparer.report(available) }
        startBlocked(fixture, recovery)

        // When
        send(AppSessionIntent.ResolutionSelected(option.code)) { prompting { copy(confirmation = option) } }
        assertEquals(emptyList(), fixture.preparer.resolutions)
        send(AppSessionIntent.ResolutionConfirmed) {
            prompting { copy(confirmation = null, resolvingCode = option.code) }
        }

        // Then
        receive(ReadinessReceived(available)) {
            copy(phase = LaunchPhase.DataAvailable, legacyData = LegacyDataState.IMPORTED)
        }
        receive(ReadinessReceived(available))
        assertEquals(listOf(option.code to "legacyStoreRetired"), fixture.preparer.resolutions)
    }
}
