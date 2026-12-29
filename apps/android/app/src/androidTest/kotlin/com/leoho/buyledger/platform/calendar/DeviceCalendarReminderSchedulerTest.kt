package com.leoho.buyledger.platform.calendar

import android.content.ContentResolver
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeoutOrNull
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.ZonedDateTime
import java.time.temporal.ChronoField
import java.time.temporal.ChronoUnit
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds

/** 測試提醒實際寫進裝置行事曆的內容，以及系統排定的提示時間 */
class DeviceCalendarReminderSchedulerTest {

    /** 測試自己的行事曆 */
    private val calendar = TestCalendar()

    /** 裝置的時區 */
    private val timeZone = MutableStateFlow(ZoneId.of("Asia/Taipei"))

    /** 受測的實作 */
    private val scheduler = calendar.makeScheduler(timeZone)

    /** 刪除測試的行事曆與事件 */
    @AfterTest
    fun tearDown() {
        calendar.close()
    }

    /** 驗證系統讀回的行事曆可以寫入，測試的行事曆才符合正式的選擇條件 */
    @Test
    fun access_已經允許_看得到可以寫入的行事曆() {
        // When
        val target = calendar.store.calendars()?.forNewReminder()

        // Then
        assertEquals(CalendarAccess.GRANTED, scheduler.access())
        assertTrue(target != null, "沒有可以寫入的行事曆")
    }

    /** 驗證台北 4 月 20 日 18:00 的提醒存成當天的全天事件，提示在零點之後 1,080 分鐘 */
    @Test
    fun addReminder_台北十八點_存成當天的全天事件() = runBlocking<Unit> {
        // Given
        val date = LocalDate.of(2026, 4, 20)

        // When
        val creation = scheduler.addReminder(makeReminder(date, minuteOfDay = 1_080))

        // Then
        val event = calendar.events().single()
        assertEquals(CalendarReminderCreation.Created(event.id.toString()), creation)
        val expected = TestCalendarEvent(
            id = event.id,
            title = "「四月韓國團」訂購提醒",
            isAllDay = true,
            timeZoneId = "UTC",
            startUtcMillis = date.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli(),
            endUtcMillis = date
                .plusDays(1)
                .atStartOfDay(ZoneOffset.UTC)
                .toInstant()
                .toEpochMilli(),
            reminderMinutes = listOf(-1_080),
        )
        assertEquals(expected, event)
    }

    /** 驗證提示寫不進去時回報失敗，同一批的事件也不留在行事曆 */
    @Test
    fun addReminder_提示失敗_不留下事件() = runBlocking<Unit> {
        // Given
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val provider = FailingReminderProvider(context.contentResolver)
        val events = calendar.makeStore(ContentResolver.wrap(provider))

        // When
        val creation = calendar
            .makeScheduler(timeZone, events)
            .addReminder(makeReminder(LocalDate.of(2026, 4, 20), minuteOfDay = 540))

        // Then
        assertEquals(CalendarReminderCreation.Failed, creation)
        assertEquals(1, provider.batchCount)
        assertEquals(emptyList(), calendar.events())
    }

    // spectra-scenario: campaign-calendar-reminder / All-day event on the chosen date with alert at the chosen time
    /** 驗證系統把提示排定在選好的時間，證明全天事件可以在當天零點之後提示 */
    @Test
    fun addReminder_兩小時後_系統排定在選好的時間() = runBlocking<Unit> {
        // Given
        // 系統以裝置的時區與實際的時間排定提示，所以這裡不能使用固定的時間；零點前後的分鐘數有特別的處理，所以避開
        val deviceZone = ZoneId.systemDefault()
        timeZone.value = deviceZone
        val twoHoursLater = ZonedDateTime.now(deviceZone).plusHours(2).truncatedTo(ChronoUnit.MINUTES)
        val alarm = if (twoHoursLater[ChronoField.MINUTE_OF_DAY] > 1) twoHoursLater else twoHoursLater.plusMinutes(2)

        // When
        val reminder = makeReminder(alarm.toLocalDate(), minuteOfDay = alarm[ChronoField.MINUTE_OF_DAY])
        val creation = scheduler.addReminder(reminder)

        // Then
        val eventId = assertIs<CalendarReminderCreation.Created>(creation).eventIdentifier.toLong()
        assertEquals(listOf(alarm.toInstant().toEpochMilli()), awaitScheduledAlarms(eventId))
    }

    /** 驗證移除替同一個開團建立的事件，其他開團的事件不變 */
    @Test
    fun removeReminder_兩個開團各有事件_只移除指定的() = runBlocking<Unit> {
        // Given
        val date = LocalDate.of(2026, 4, 20)
        val removed = scheduler.addReminder(makeReminder(date, minuteOfDay = 540))
        scheduler.addReminder(makeReminder(date, minuteOfDay = 540, campaignId = "CMP-2"))
        val (removedId, keptId) = calendar.events().map { it.id }
        assertEquals(CalendarReminderCreation.Created(removedId.toString()), removed)

        // When
        val isRemoved = scheduler.removeReminder(CAMPAIGN_ID, removedId.toString())

        // Then
        assertTrue(isRemoved)
        assertEquals(listOf(keptId), calendar.events().map { it.id })
    }

    // spectra-scenario: campaign-calendar-reminder / The event is already gone when the reminder is removed
    /** 驗證事件已經由使用者在行事曆刪除時，移除算成功 */
    @Test
    fun removeReminder_事件已經不在_回報成功() = runBlocking<Unit> {
        // Given
        scheduler.addReminder(makeReminder(LocalDate.of(2026, 4, 20), minuteOfDay = 540))
        val eventId = calendar.events().single().id
        assertTrue(calendar.store.delete(eventId))

        // When
        val isRemoved = scheduler.removeReminder(CAMPAIGN_ID, eventId.toString())

        // Then
        assertTrue(isRemoved)
    }

    /**
     * 建立四月韓國團的提醒
     *
     * @param date 提醒的日期
     * @param minuteOfDay 當天第幾分鐘提示
     * @param campaignId 開團的識別碼
     * @return 提醒
     */
    private fun makeReminder(
        date: LocalDate,
        minuteOfDay: Int,
        campaignId: String = CAMPAIGN_ID,
    ) = CalendarReminder(
        campaignId = campaignId,
        campaignName = "四月韓國團",
        dayStartEpochMillis = date.atStartOfDay(timeZone.value).toInstant().toEpochMilli(),
        alarmMinuteOfDay = minuteOfDay,
    )

    /**
     * 等系統排定一個事件的提示；系統收到改變之後過幾秒才排定
     *
     * @param eventId 事件的識別碼
     * @return 排定的時間 (Unix 毫秒)；太久沒有排定時是空的
     */
    private suspend fun awaitScheduledAlarms(eventId: Long): List<Long> = withTimeoutOrNull(ALARM_TIMEOUT) {
        var alarmTimes = calendar.scheduledAlarmTimes(eventId)
        while (alarmTimes.isEmpty()) {
            delay(ALARM_POLL_INTERVAL)
            alarmTimes = calendar.scheduledAlarmTimes(eventId)
        }
        alarmTimes
    }.orEmpty()

    /** 測試共用的資料 */
    private companion object {

        /** 提醒所屬的開團 */
        const val CAMPAIGN_ID = "CMP-1"

        /** 等系統排定提示的上限 */
        val ALARM_TIMEOUT = 60.seconds

        /** 查詢有沒有排定的間隔 */
        val ALARM_POLL_INTERVAL = 500.milliseconds
    }
}
