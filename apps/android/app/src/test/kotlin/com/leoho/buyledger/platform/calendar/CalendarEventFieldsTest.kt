package com.leoho.buyledger.platform.calendar

import android.provider.CalendarContract
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.time.Instant

/** 測試提醒換成行事曆事件的內容，以及放提醒的行事曆 */
class CalendarEventFieldsTest {

    // spectra-scenario: campaign-calendar-reminder / All-day event on the chosen date with alert at the chosen time
    /** 驗證台北的 5 月 2 日換成同一天的全天事件，在當天 9 點提示 */
    @Test
    fun toEventFields_台北九點_同一天的全天事件() {
        // Given
        val reminder = makeReminder(dayStart = "2026-05-01T16:00:00Z", alarmMinuteOfDay = 540)

        // When
        val fields = reminder.toEventFields(ZoneId.of("Asia/Taipei"))

        // Then
        val expected = CalendarEventFields(
            title = "「東京五月團」訂購提醒",
            startUtcMillis = Instant.parse("2026-05-02T00:00:00Z").toEpochMilliseconds(),
            endUtcMillis = Instant.parse("2026-05-03T00:00:00Z").toEpochMilliseconds(),
            reminderMinutes = -540,
            campaignId = CAMPAIGN_ID,
        )
        assertEquals(expected, fields)
    }

    /** 驗證比 UTC 晚的時區也不會換到前一天或後一天 */
    @Test
    fun toEventFields_紐約_日期不偏移() {
        // Given
        val reminder = makeReminder(dayStart = "2026-05-02T04:00:00Z", alarmMinuteOfDay = 0)

        // When
        val fields = reminder.toEventFields(ZoneId.of("America/New_York"))

        // Then
        assertEquals(Instant.parse("2026-05-02T00:00:00Z").toEpochMilliseconds(), fields.startUtcMillis)
        assertEquals(0, fields.reminderMinutes)
    }

    /** 驗證 0 時 1 分不會寫成系統的預設值，前後一分鐘照原本的時間 */
    @Test
    fun toEventFields_零時一分_不使用系統預設值() {
        // When
        val minutes = (0..2).map { minute ->
            makeReminder(dayStart = "2026-05-02T00:00:00Z", alarmMinuteOfDay = minute)
                .toEventFields(ZoneId.of("UTC"))
                .reminderMinutes
        }

        // Then
        assertEquals(listOf(0, 0, -2), minutes)
    }

    /** 驗證主要行事曆優先，唯讀與隱藏的行事曆不選 */
    @Test
    fun forNewReminder_主要行事曆可以寫入_選主要行事曆() {
        // Given
        val calendars = listOf(
            makeCalendar(id = 1),
            makeCalendar(id = 2, accessLevel = CalendarContract.Calendars.CAL_ACCESS_READ, isPrimary = true),
            makeCalendar(id = 3, isPrimary = true, isVisible = false),
            makeCalendar(id = 4, isPrimary = true),
        )

        // When
        val calendar = calendars.forNewReminder()

        // Then
        assertEquals(4, calendar?.id)
    }

    /** 驗證沒有可以寫入的主要行事曆時，固定選識別碼最小的 */
    @Test
    fun forNewReminder_沒有主要行事曆_選識別碼最小的() {
        // Given
        val calendars = listOf(
            makeCalendar(id = 9),
            makeCalendar(id = 5, accessLevel = CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR),
        )

        // When
        val calendar = calendars.forNewReminder()

        // Then
        assertEquals(5, calendar?.id)
    }

    /** 驗證都不能寫入時沒有結果 */
    @Test
    fun forNewReminder_都不能寫入_沒有結果() {
        // Given
        val calendars = listOf(
            makeCalendar(id = 1, accessLevel = CalendarContract.Calendars.CAL_ACCESS_READ),
            makeCalendar(id = 2, isVisible = false),
        )

        // When
        val calendar = calendars.forNewReminder()

        // Then
        assertNull(calendar)
    }

    /**
     * 建立一個提醒
     *
     * @param dayStart 提醒當天的零點
     * @param alarmMinuteOfDay 從零點到提示的分鐘數
     * @return 提醒
     */
    private fun makeReminder(dayStart: String, alarmMinuteOfDay: Int) = CalendarReminder(
        campaignId = CAMPAIGN_ID,
        campaignName = "東京五月團",
        dayStartEpochMillis = Instant.parse(dayStart).toEpochMilliseconds(),
        alarmMinuteOfDay = alarmMinuteOfDay,
    )

    /**
     * 建立一個行事曆，沒有指定時是有顯示、可以寫入的一般行事曆
     *
     * @param id 識別碼
     * @param accessLevel 權限
     * @param isPrimary 是否是主要行事曆
     * @param isVisible 是否顯示
     * @return 行事曆
     */
    private fun makeCalendar(
        id: Long,
        accessLevel: Int = CalendarContract.Calendars.CAL_ACCESS_OWNER,
        isPrimary: Boolean = false,
        isVisible: Boolean = true,
    ) = DeviceCalendar(id, accessLevel, isPrimary, isVisible)

    /** 測試共用的值 */
    private companion object {

        /** 開團的識別碼 */
        const val CAMPAIGN_ID = "CMP-1"
    }
}
