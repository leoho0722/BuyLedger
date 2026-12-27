package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlin.coroutines.cancellation.CancellationException

/** App 使用系統行事曆的權限 */
public enum class CalendarAccess {

    /** 還沒有詢問過使用者 */
    NOT_DETERMINED,

    /** 可以讀寫 */
    GRANTED,

    /** 使用者拒絕，可以到系統設定開啟 */
    DENIED,

    /** 裝置政策限制，使用者無法自行開啟 */
    RESTRICTED,
}

/**
 * 一個要加進系統行事曆的全天提醒；顯示的標題由平台以開團名稱組成
 *
 * @property campaignId 開團的識別碼，平台可以記在事件上，移除時確認事件屬於這個開團
 * @property campaignName 開團的名稱
 * @property dayStartEpochMillis 提醒當天在裝置時區的零點 (Unix 毫秒)
 * @property alarmMinuteOfDay 從當天零點到提示時間的分鐘數
 */
public data class CalendarReminder(
    val campaignId: String,
    val campaignName: String,
    val dayStartEpochMillis: Long,
    val alarmMinuteOfDay: Int,
)

/** 建立提醒的結果 */
public sealed interface CalendarReminderCreation {

    /**
     * 已加進系統行事曆
     *
     * @property eventIdentifier 事件識別碼，移除時使用
     */
    public data class Created(val eventIdentifier: String) : CalendarReminderCreation

    /** 找不到可以寫入的行事曆 */
    public data object NoWritableCalendar : CalendarReminderCreation

    /** 沒有建立成功，或取不到事件識別碼 */
    public data object Failed : CalendarReminderCreation
}

/** 平台在系統行事曆建立與移除提醒的能力 */
public interface CalendarReminderScheduler {

    /**
     * 目前的權限，不詢問使用者；可能在任何執行緒呼叫，實作不可等待或切換 actor
     *
     * @return 目前的權限
     */
    public fun access(): CalendarAccess

    /**
     * 還沒有詢問過時詢問使用者
     *
     * @return 詢問之後的權限，不會是 [CalendarAccess.NOT_DETERMINED]
     */
    public suspend fun requestAccess(): CalendarAccess

    /**
     * 建立提醒；要先取得權限
     *
     * @param reminder 要建立的提醒
     * @return 事件識別碼或失敗的種類
     */
    public suspend fun addReminder(reminder: CalendarReminder): CalendarReminderCreation

    /**
     * 移除提醒；事件已經不存在時也算成功
     *
     * 不詢問權限；沒有完整權限時查不到事件，要回報失敗，不能當成事件已經不存在
     *
     * 保存的識別碼會隨備份帶到另一台裝置。識別碼只在一台裝置內唯一的平台要先確認事件是為這個開團建立的，不是時
     * 不移除並回報成功
     *
     * @param campaignId 事件所屬開團的識別碼
     * @param eventIdentifier 建立時得到的事件識別碼
     * @return 沒有完整權限或移除失敗時為 `false`
     */
    public suspend fun removeReminder(campaignId: String, eventIdentifier: String): Boolean
}

/**
 * 詢問權限，平台丟出的錯誤視為拒絕
 *
 * @return 詢問之後的權限
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun CalendarReminderScheduler.requestAccessOrDenied(): CalendarAccess =
    callPlatform(onFailure = { CalendarAccess.DENIED }) { requestAccess() }

/**
 * 建立提醒，平台丟出的錯誤視為建立失敗
 *
 * @param reminder 要建立的提醒
 * @return 事件識別碼或失敗的種類
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun CalendarReminderScheduler.addReminderOrFailure(
    reminder: CalendarReminder,
): CalendarReminderCreation =
    callPlatform<CalendarReminderCreation>(onFailure = { CalendarReminderCreation.Failed }) { addReminder(reminder) }

/**
 * 移除提醒，平台丟出的錯誤視為移除失敗
 *
 * @param campaignId 事件所屬開團的識別碼
 * @param eventIdentifier 建立時得到的事件識別碼
 * @return 移除失敗時為 `false`
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun CalendarReminderScheduler.removeReminderOrFailure(
    campaignId: String,
    eventIdentifier: String,
): Boolean = callPlatform(onFailure = { false }) { removeReminder(campaignId, eventIdentifier) }
