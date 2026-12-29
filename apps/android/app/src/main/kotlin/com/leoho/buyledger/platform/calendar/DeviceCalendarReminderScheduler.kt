package com.leoho.buyledger.platform.calendar

import android.content.Context
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.withContext
import java.time.ZoneId

/**
 * 把開團的提醒寫進裝置的行事曆
 *
 * 事件識別碼是這台裝置的流水號，還原到另一台裝置之後可能是別的事件，所以建立時標記 App 與開團，移除前先確認標記
 *
 * @property permission 讀寫行事曆的權限
 * @property events 讀寫行事曆的內容
 * @property packageName 這個 App 的套件名稱，和建立事件時標記的相同
 * @property timeZone 裝置目前的時區，判定提醒是哪一天
 * @property ioDispatcher 讀寫行事曆的派送器
 */
class DeviceCalendarReminderScheduler internal constructor(
    private val permission: CalendarPermission,
    private val events: CalendarEventStore,
    private val packageName: String,
    private val timeZone: StateFlow<ZoneId>,
    private val ioDispatcher: CoroutineDispatcher,
) : CalendarReminderScheduler {

    /**
     * 以系統的權限與行事曆建立
     *
     * @param context application context
     * @param activityBridge 開啟權限對話框時取得目前 Activity 的途徑
     * @param timeZone 裝置目前的時區
     * @param ioDispatcher 讀寫行事曆的派送器
     */
    constructor(
        context: Context,
        activityBridge: ActivityBridge,
        timeZone: StateFlow<ZoneId>,
        ioDispatcher: CoroutineDispatcher,
    ) : this(
        permission = DeviceCalendarPermission(context, activityBridge),
        events = ContentResolverCalendarEventStore(context.contentResolver, context.packageName),
        packageName = context.packageName,
        timeZone = timeZone,
        ioDispatcher = ioDispatcher,
    )

    /**
     * 目前的權限；系統不區分還沒詢問與已經拒絕，沒有權限時都回報還沒詢問
     *
     * @return [CalendarAccess.GRANTED] 或 [CalendarAccess.NOT_DETERMINED]
     */
    override fun access(): CalendarAccess =
        if (permission.isGranted()) CalendarAccess.GRANTED else CalendarAccess.NOT_DETERMINED

    /**
     * 還沒有權限時詢問使用者
     *
     * @return [CalendarAccess.GRANTED] 或 [CalendarAccess.DENIED]；系統不說明原因，所以不回報受限制
     */
    override suspend fun requestAccess(): CalendarAccess =
        if (permission.isGranted() || permission.request()) CalendarAccess.GRANTED else CalendarAccess.DENIED

    /**
     * 在主要行事曆新增全天事件與提示
     *
     * @param reminder 要建立的提醒
     * @return 事件識別碼或失敗的種類
     */
    override suspend fun addReminder(reminder: CalendarReminder): CalendarReminderCreation =
        withContext(ioDispatcher) { create(reminder) }

    /**
     * 移除事件；沒有權限時不詢問，回報沒有移除
     *
     * @param campaignId 事件所屬開團的識別碼
     * @param eventIdentifier 建立時得到的事件識別碼
     * @return 事件不存在或不是替這個開團建立的時為 `true`，不更動行事曆
     */
    override suspend fun removeReminder(campaignId: String, eventIdentifier: String): Boolean =
        withContext(ioDispatcher) { permission.isGranted() && remove(campaignId, eventIdentifier) }

    /**
     * 選出放提醒的行事曆，再新增事件與提示
     *
     * @param reminder 要建立的提醒
     * @return 事件識別碼或失敗的種類
     */
    private fun create(reminder: CalendarReminder): CalendarReminderCreation {
        val calendars = events.calendars() ?: return CalendarReminderCreation.Failed
        val calendar = calendars.forNewReminder() ?: return CalendarReminderCreation.NoWritableCalendar
        val fields = reminder.toEventFields(timeZone.value)
        val eventId = events.insertEvent(calendar.id, fields) ?: return CalendarReminderCreation.Failed
        return CalendarReminderCreation.Created(eventId.toString())
    }

    /**
     * 確認事件是替這個開團建立的，再刪除
     *
     * @param campaignId 事件所屬開團的識別碼
     * @param eventIdentifier 建立時得到的事件識別碼
     * @return 查詢或刪除失敗時為 `false`
     */
    private fun remove(campaignId: String, eventIdentifier: String): Boolean {
        // 其他平台建立的識別碼不是數字，這台裝置沒有它的事件
        val eventId = eventIdentifier.toLongOrNull() ?: return true
        return when (val lookup = events.find(eventId)) {
            CalendarEventLookup.Failed -> false

            CalendarEventLookup.Missing -> true

            is CalendarEventLookup.Found -> {
                val isOwned = lookup.packageName == packageName && lookup.campaignId == campaignId
                !isOwned || events.delete(eventId)
            }
        }
    }
}
