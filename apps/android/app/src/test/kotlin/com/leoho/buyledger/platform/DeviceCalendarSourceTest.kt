package com.leoho.buyledger.platform

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import kotlinx.coroutines.flow.MutableStateFlow
import java.time.ZoneId
import java.util.Calendar
import java.util.Locale
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試裝置時區與週起始日的讀取 */
class DeviceCalendarSourceTest {

    /** 測試之前的預設語言 */
    private val originalLocale = Locale.getDefault()

    /** 恢復預設語言 */
    @AfterTest
    fun tearDown() {
        Locale.setDefault(originalLocale)
    }

    /** 驗證 App 執行中更改時區與週起始日後，下一次讀到新的設定 */
    @Test
    fun current_執行中更改設定_讀到新的設定() {
        // Given
        val timeZone = MutableStateFlow(ZoneId.of("Asia/Taipei"))
        var firstWeekday = 1
        val source = DeviceCalendarSource(timeZone, firstWeekday = { firstWeekday })
        val before = source.current()

        // When
        timeZone.value = ZoneId.of("Asia/Tokyo")
        firstWeekday = 2
        val after = source.current()

        // Then
        assertEquals(LedgerCalendarSettings(timeZoneId = "Asia/Taipei", firstWeekday = 1), before)
        assertEquals(LedgerCalendarSettings(timeZoneId = "Asia/Tokyo", firstWeekday = 2), after)
    }

    /** 驗證 App 的語言是沒有地區的英文時，週起始日仍依系統語言的地區決定 */
    @Test
    fun firstDayOfWeek_App語言沒有地區_依系統語言的地區() {
        // Given
        // 個別 App 語言會成為行程的預設語言
        Locale.setDefault(Locale.ENGLISH)

        // When
        val weekdays = listOf(Locale.UK, Locale.US).map(::firstDayOfWeek)

        // Then
        assertEquals(listOf(Calendar.MONDAY, Calendar.SUNDAY), weekdays)
    }
}
