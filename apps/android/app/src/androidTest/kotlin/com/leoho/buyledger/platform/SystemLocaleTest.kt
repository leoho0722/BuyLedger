package com.leoho.buyledger.platform

import android.content.res.Configuration
import android.content.res.Resources
import androidx.test.platform.app.InstrumentationRegistry
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試在裝置上取得系統語言 */
class SystemLocaleTest {

    /** 驗證 context 使用別的語言時仍取得系統的語言；以它代替個別 App 語言，不改變裝置的設定 */
    @Test
    fun systemLocale_App使用別的語言_仍是系統的語言() {
        // Given
        val systemLanguage = Resources.getSystem().configuration.locales[0]
        val appLanguage = if (systemLanguage.language == Locale.JAPAN.language) Locale.FRANCE else Locale.JAPAN
        val configuration = Configuration().apply { setLocale(appLanguage) }

        // When
        val context =
            InstrumentationRegistry.getInstrumentation().targetContext.createConfigurationContext(configuration)

        // Then
        assertEquals(systemLanguage, systemLocale(context))
    }
}
