package com.leoho.buyledger.platform.calendar

import android.provider.CalendarContract
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * 寫進系統行事曆的全天事件
 *
 * @property title 事件的標題
 * @property startUtcMillis 提醒當天在 UTC 的零點 (Unix 毫秒)；全天事件一律以 UTC 表示日期
 * @property endUtcMillis 隔天在 UTC 的零點 (Unix 毫秒)
 * @property reminderMinutes 在事件開始前幾分鐘提示；負數是開始之後
 * @property campaignId 事件所屬開團的識別碼，移除時用來確認
 */
internal data class CalendarEventFields(
    val title: String,
    val startUtcMillis: Long,
    val endUtcMillis: Long,
    val reminderMinutes: Int,
    val campaignId: String,
)

/**
 * 裝置上的一個行事曆
 *
 * @property id 行事曆的識別碼
 * @property accessLevel 使用者對它的權限，數字越大權限越多
 * @property isPrimary 是否是帳號的主要行事曆
 * @property isVisible 是否顯示；系統不替隱藏的行事曆提示
 */
internal data class DeviceCalendar(
    val id: Long,
    val accessLevel: Int,
    val isPrimary: Boolean,
    val isVisible: Boolean,
)

/**
 * 換成全天事件；標題和 iOS 相同，不隨語言改變
 *
 * @receiver 要建立的提醒
 * @param timeZone 裝置的時區，判定提醒是哪一天
 * @return 事件的內容
 */
internal fun CalendarReminder.toEventFields(timeZone: ZoneId): CalendarEventFields {
    val date = Instant.ofEpochMilli(dayStartEpochMillis).atZone(timeZone).toLocalDate()
    val reminderMinutes = -alarmMinuteOfDay
    return CalendarEventFields(
        title = "「$campaignName」訂購提醒",
        startUtcMillis = date.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli(),
        endUtcMillis = date
            .plusDays(1)
            .atStartOfDay(ZoneOffset.UTC)
            .toInstant()
            .toEpochMilli(),
        // 這個數字對系統的意義是「使用預設值」，所以 0 時 1 分的提醒提早一分鐘
        reminderMinutes = if (reminderMinutes == CalendarContract.Reminders.MINUTES_DEFAULT) 0 else reminderMinutes,
        campaignId = campaignId,
    )
}

/**
 * 選出放新提醒的行事曆：可以寫入而且有顯示的，主要行事曆優先
 *
 * @receiver 裝置上的所有行事曆
 * @return 選出的行事曆，多個符合時固定是識別碼最小的；都不能寫入時為 `null`
 */
internal fun List<DeviceCalendar>.forNewReminder(): DeviceCalendar? =
    filter { it.isVisible && it.accessLevel >= CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR }
        .minWithOrNull(compareByDescending<DeviceCalendar> { it.isPrimary }.thenBy { it.id })
