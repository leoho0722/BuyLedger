package com.leoho.buyledger.platform.preferences

import android.content.Context
import android.content.res.Configuration
import android.os.LocaleList
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers

/** 測試還沒選過 App 語言時，怎麼由裝置的語言得知目前的語言 */
class DeviceAppLanguageTest {

    // spectra-scenario: android-app / The first launch on an English device
    /** 驗證使用裝置語言清單裡第一個支援的語言，都不支援時是正體中文；繁體中文不分地區都支援，簡體中文不支援 */
    @Test
    fun current_沒有選過語言_和畫面使用的語言相同() {
        // Given
        val expected = mapOf(
            "en-US" to PreferredLanguage.ENGLISH,
            "en-GB" to PreferredLanguage.ENGLISH,
            "zh-Hant-TW" to PreferredLanguage.TRADITIONAL_CHINESE,
            "zh-Hant-HK" to PreferredLanguage.TRADITIONAL_CHINESE,
            "ja-JP" to PreferredLanguage.TRADITIONAL_CHINESE,
            "ja-JP,en-US" to PreferredLanguage.ENGLISH,
            "zh-Hant-HK,en-US" to PreferredLanguage.TRADITIONAL_CHINESE,
            "fr-FR,zh-Hant-TW" to PreferredLanguage.TRADITIONAL_CHINESE,
            "zh-Hans-CN,en-US" to PreferredLanguage.ENGLISH,
        )

        // When
        val languages = expected.mapValues { (languageTags, _) ->
            DeviceAppLanguage(makeContext(languageTags), CoroutineScope(Dispatchers.Main)).current()
        }

        // Then
        assertEquals(expected, languages)
    }

    /**
     * 建立使用指定語言的 context
     *
     * @param languageTags 裝置的語言清單，以逗號分隔
     * @return 字串資源依這份清單選用的 context
     */
    private fun makeContext(languageTags: String): Context {
        val configuration = Configuration().apply { setLocales(LocaleList.forLanguageTags(languageTags)) }
        return InstrumentationRegistry.getInstrumentation().targetContext.createConfigurationContext(configuration)
    }
}
