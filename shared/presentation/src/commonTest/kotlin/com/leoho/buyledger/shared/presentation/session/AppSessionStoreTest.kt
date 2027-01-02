@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 App 層級 Store 提供的介面語言 */
class AppSessionStoreTest {

    /** 受測 Store 的依賴 */
    private val fixture = AppSessionFixture()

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
}
