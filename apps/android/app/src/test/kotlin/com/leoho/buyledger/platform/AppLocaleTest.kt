package com.leoho.buyledger.platform

import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試系統沒有給出語言時採用的語言 */
class AppLocaleTest {

    /** 驗證語言清單是空的時候使用正體中文而不會當掉，有語言時不改變 */
    @Test
    fun orDefaultLanguage_有沒有語言_沒有時使用正體中文() {
        // Given
        val firstLocales = listOf(null, Locale.JAPAN, Locale.US)

        // When
        val locales = firstLocales.map { it.orDefaultLanguage() }

        // Then
        assertEquals(listOf(Locale.TAIWAN, Locale.JAPAN, Locale.US), locales)
    }
}
