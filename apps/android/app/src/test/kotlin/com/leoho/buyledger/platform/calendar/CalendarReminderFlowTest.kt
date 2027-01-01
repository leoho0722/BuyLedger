package com.leoho.buyledger.platform.calendar

import android.provider.CalendarContract
import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.runTest
import java.time.ZoneId
import java.time.ZoneOffset
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試建立與移除提醒的流程；行事曆與權限使用替身 */
class CalendarReminderFlowTest {

    /** 代替系統行事曆，一開始有一個可以寫入的行事曆 */
    private val calendar = MockCalendarEventStore()

    /** 代替系統權限，一開始已經允許 */
    private val permission = MockCalendarPermission()

    /** 受測的實作 */
    private val scheduler = DeviceCalendarReminderScheduler(
        permission = permission,
        events = calendar,
        packageName = APP,
        timeZone = MutableStateFlow<ZoneId>(ZoneOffset.UTC),
        ioDispatcher = Dispatchers.Unconfined,
    )

    /** 驗證沒有權限時回報還沒詢問，讀取權限時不詢問使用者 */
    @Test
    fun access_沒有權限_回報還沒詢問() {
        // Given
        permission.isAllowed = false

        // Then
        assertEquals(CalendarAccess.NOT_DETERMINED, scheduler.access())
        assertEquals(0, permission.requestCount)
    }

    // spectra-scenario: campaign-calendar-reminder / Granted access does not route to the denial path
    /** 驗證已經允許時不再詢問 */
    @Test
    fun requestAccess_已經允許_不詢問() = runTest {
        // Then
        assertEquals(CalendarAccess.GRANTED, scheduler.requestAccess())
        assertEquals(CalendarAccess.GRANTED, scheduler.access())
        assertEquals(0, permission.requestCount)
    }

    /** 驗證詢問之後依使用者的回答回報 */
    @Test
    fun requestAccess_使用者回答_回報結果() = runTest {
        for ((answer, expected) in listOf(true to CalendarAccess.GRANTED, false to CalendarAccess.DENIED)) {
            // Given
            permission.isAllowed = false
            permission.answer = answer

            // Then
            assertEquals(expected, scheduler.requestAccess())
        }
        assertEquals(2, permission.requestCount)
    }

    /** 驗證事件與提示都寫入，並回報事件的識別碼 */
    @Test
    fun addReminder_可以寫入_建立事件與提示() = runTest {
        // When
        val creation = scheduler.addReminder(reminder)

        // Then
        val event = calendar.events.entries.single()
        assertEquals(CalendarReminderCreation.Created(event.key.toString()), creation)
        assertEquals(MockCalendarEvent(APP, CAMPAIGN_ID, reminderMinutes = -540), event.value)
    }

    // spectra-scenario: campaign-calendar-reminder / No writable calendar is not a permission message
    /** 驗證沒有可以寫入的行事曆時有自己的結果，不新增事件 */
    @Test
    fun addReminder_沒有可以寫入的行事曆_回報原因() = runTest {
        // Given
        calendar.deviceCalendars = emptyList()

        // Then
        assertEquals(CalendarReminderCreation.NoWritableCalendar, scheduler.addReminder(reminder))
        assertTrue(calendar.events.isEmpty())
    }

    /** 驗證讀取行事曆或寫入失敗時回報失敗 */
    @Test
    fun addReminder_讀寫失敗_回報失敗() = runTest {
        for (failure in listOf(CalendarStep.LIST, CalendarStep.INSERT)) {
            // Given
            calendar.failure = failure

            // Then
            assertEquals(CalendarReminderCreation.Failed, scheduler.addReminder(reminder), failure.name)
        }
    }

    /** 驗證替同一個開團建立的事件會刪除 */
    @Test
    fun removeReminder_替這個開團建立的事件_刪除() = runTest {
        // Given
        calendar.events[EVENT_ID] = MockCalendarEvent(APP, CAMPAIGN_ID)

        // Then
        assertTrue(scheduler.removeReminder(CAMPAIGN_ID, "$EVENT_ID"))
        assertTrue(calendar.events.isEmpty())
    }

    /** 驗證識別碼指向別的事件時保留事件並回報成功 */
    @Test
    fun removeReminder_識別碼指向別的事件_保留並回報成功() = runTest {
        val others = listOf(
            MockCalendarEvent(packageName = null, campaignId = null),
            MockCalendarEvent(APP, campaignId = "CMP-2"),
            MockCalendarEvent("com.example.other", CAMPAIGN_ID),
        )
        for (event in others) {
            // Given
            calendar.events[EVENT_ID] = event

            // Then
            assertTrue(scheduler.removeReminder(CAMPAIGN_ID, "$EVENT_ID"), "$event")
            assertEquals(event, calendar.events[EVENT_ID])
        }
    }

    /** 驗證事件已經不存在，或識別碼來自其他平台時，都算已經移除 */
    @Test
    fun removeReminder_沒有這個事件_回報成功() = runTest {
        // Then
        assertTrue(scheduler.removeReminder(CAMPAIGN_ID, "$EVENT_ID"))
        assertTrue(scheduler.removeReminder(CAMPAIGN_ID, "5F0D9C1E-7B1B-4B0B-9C39-2D3C6B0F1A11"))
    }

    /** 驗證查詢或刪除失敗時回報沒有移除 */
    @Test
    fun removeReminder_讀寫失敗_回報沒有移除() = runTest {
        for (failure in listOf(CalendarStep.FIND, CalendarStep.DELETE)) {
            // Given
            calendar.events[EVENT_ID] = MockCalendarEvent(APP, CAMPAIGN_ID)
            calendar.failure = failure

            // Then
            assertFalse(scheduler.removeReminder(CAMPAIGN_ID, "$EVENT_ID"), failure.name)
        }
    }

    // spectra-scenario: android-app / Deleting a campaign without calendar permission
    // spectra-scenario: android-app / Turning off a reminder without calendar permission
    /** 驗證沒有權限時不詢問也不讀寫，回報沒有移除 */
    @Test
    fun removeReminder_沒有權限_不詢問並回報沒有移除() = runTest {
        // Given
        calendar.events[EVENT_ID] = MockCalendarEvent(APP, CAMPAIGN_ID)
        permission.isAllowed = false

        // Then
        assertFalse(scheduler.removeReminder(CAMPAIGN_ID, "$EVENT_ID"))
        assertEquals(0, permission.requestCount)
        assertEquals(setOf(EVENT_ID), calendar.events.keys)
    }

    /** 測試共用的值 */
    private companion object {

        /** 這個 App 的套件名稱 */
        const val APP = "com.example.app"

        /** 開團的識別碼 */
        const val CAMPAIGN_ID = "CMP-1"

        /** 事件的識別碼 */
        const val EVENT_ID = 7L

        /** 1970 年 1 月 2 日 9 點的提醒 */
        val reminder = CalendarReminder(
            campaignId = CAMPAIGN_ID,
            campaignName = "東京五月團",
            dayStartEpochMillis = 86_400_000,
            alarmMinuteOfDay = 540,
        )
    }
}

/** 讀寫行事曆的步驟，用來指定哪一步失敗 */
private enum class CalendarStep {

    /** 列出行事曆 */
    LIST,

    /** 新增事件與提示 */
    INSERT,

    /** 查詢事件 */
    FIND,

    /** 刪除事件 */
    DELETE,
}

/**
 * 替身保存的事件
 *
 * @property packageName 標記的 App
 * @property campaignId 標記的開團
 * @property reminderMinutes 提示的分鐘數；沒有提示時為 `null`
 */
private data class MockCalendarEvent(
    val packageName: String?,
    val campaignId: String?,
    val reminderMinutes: Int? = null,
)

/** 把事件放在記憶體的行事曆 */
private class MockCalendarEventStore : CalendarEventStore {

    /** 目前的事件 */
    val events = mutableMapOf<Long, MockCalendarEvent>()

    /** 裝置上的行事曆 */
    var deviceCalendars = listOf(
        DeviceCalendar(
            id = 1,
            accessLevel = CalendarContract.Calendars.CAL_ACCESS_OWNER,
            isPrimary = true,
            isVisible = true,
        ),
    )

    /** 失敗的步驟；都成功時為 `null` */
    var failure: CalendarStep? = null

    /**
     * 列出行事曆
     *
     * @return [deviceCalendars]，指定失敗時為 `null`
     */
    override fun calendars(): List<DeviceCalendar>? = deviceCalendars.takeIf { failure != CalendarStep.LIST }

    /**
     * 新增事件與提示
     *
     * @param calendarId 放事件的行事曆，不使用
     * @param fields 事件與提示的內容
     * @return 識別碼，指定失敗時為 `null`
     */
    override fun insertEvent(calendarId: Long, fields: CalendarEventFields): Long? {
        if (failure == CalendarStep.INSERT) return null
        val id = events.size + 1L
        events[id] = MockCalendarEvent("com.example.app", fields.campaignId, fields.reminderMinutes)
        return id
    }

    /**
     * 查詢事件
     *
     * @param eventId 事件的識別碼
     * @return 事件的標記
     */
    override fun find(eventId: Long): CalendarEventLookup {
        if (failure == CalendarStep.FIND) return CalendarEventLookup.Failed
        val event = events[eventId] ?: return CalendarEventLookup.Missing
        return CalendarEventLookup.Found(event.packageName, event.campaignId)
    }

    /**
     * 刪除事件
     *
     * @param eventId 事件的識別碼
     * @return 有沒有成功
     */
    override fun delete(eventId: Long): Boolean {
        if (failure == CalendarStep.DELETE) return false
        events -= eventId
        return true
    }
}

/** 由測試決定使用者怎麼回答的權限 */
private class MockCalendarPermission : CalendarPermission {

    /** 目前是否允許 */
    var isAllowed = true

    /** 使用者下一次的回答 */
    var answer = true

    /** 詢問的次數 */
    var requestCount = 0
        private set

    /**
     * 目前的權限
     *
     * @return [isAllowed]
     */
    override fun isGranted(): Boolean = isAllowed

    /**
     * 立刻以 [answer] 回答
     *
     * @return 回答之後的權限
     */
    override suspend fun request(): Boolean {
        requestCount++
        isAllowed = answer
        return isAllowed
    }
}
