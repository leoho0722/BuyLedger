package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.addReminderOrFailure
import com.leoho.buyledger.shared.capabilities.removeReminderOrFailure
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.faultCode
import kotlin.time.Instant
import kotlinx.datetime.toLocalDateTime

/** 依儲存結果要對系統行事曆做的事 */
internal enum class CampaignReminderAction {

    /** 不用改 */
    NONE,

    /** 建立事件 */
    CREATE,

    /** 以新事件取代舊事件 */
    REBUILD,

    /** 移除事件 */
    REMOVE,
}

/**
 * 由儲存結果與目前的提醒決定要做的事
 *
 * @param request 儲存後的提醒設定
 * @param link 目前保存的提醒；沒有時為 `null`
 * @return 事件標題帶開團名稱，改名或改時間時要重建
 */
internal fun reminderAction(
    request: CampaignReminderRequest.Saved,
    link: CampaignReminderLink?,
): CampaignReminderAction {
    if (link == null) {
        return if (request.wantsReminder) CampaignReminderAction.CREATE else CampaignReminderAction.NONE
    }
    if (!request.wantsReminder) return CampaignReminderAction.REMOVE
    val previousName = request.previousName
    val isRenamed = previousName != null && nameKey(previousName) != nameKey(request.campaignName)
    val isRescheduled = link.reminderTimestamp.toEpochMilliseconds() != request.reminderEpochMillis
    return if (isRenamed || isRescheduled) CampaignReminderAction.REBUILD else CampaignReminderAction.NONE
}

/**
 * 一次提醒寫入的結果
 *
 * @property link 新保存的提醒；沒有建立時為 `null`
 * @property isLinkRemoved 保存的提醒是否已清除
 * @property notice 要告知使用者的事；沒有時為 `null`
 * @property failureCode 資料寫入失敗時記進 log 的代碼
 */
internal data class CampaignReminderOutcome(
    val link: CampaignReminderLink? = null,
    val isLinkRemoved: Boolean = false,
    val notice: CampaignNotice? = null,
    val failureCode: String? = null,
)

/** 刪除開團的結果 */
internal sealed interface CampaignDeletion {

    /**
     * 開團已刪除
     *
     * @property isEventRemoved 行事曆事件是否已移除；沒有提醒時為 `true`
     */
    data class Removed(val isEventRemoved: Boolean) : CampaignDeletion

    /**
     * 開團沒有刪除成功
     *
     * @property code 記進 log 的失敗代碼
     */
    data class Failed(val code: String) : CampaignDeletion
}

/**
 * 建立、重建與移除行事曆事件，並保存事件識別碼
 *
 * 寫入的函式只能在寫入副作用內呼叫，事件與識別碼才不會只完成一半
 *
 * @property edits 開團與提醒的寫入
 * @property scheduler 系統行事曆
 */
internal class CampaignReminderReconciler(
    private val edits: CampaignEdits,
    private val scheduler: CalendarReminderScheduler,
) {

    /**
     * 建立事件並保存識別碼；重建時新識別碼保存成功後才移除舊事件
     *
     * 識別碼沒有保存成功時移除剛建立的事件，舊事件與舊識別碼保持不變
     *
     * @param request 要建立提醒的開團
     * @param previousEventIdentifier 要被取代的舊事件；第一次建立時為 `null`
     * @param calendar 決定提醒是哪一天、幾點的日曆
     * @return 保存的提醒或失敗的種類
     */
    suspend fun create(
        request: CampaignReminderRequest.Saved,
        previousEventIdentifier: String?,
        calendar: LedgerCalendar,
    ): CampaignReminderOutcome {
        val timestamp = Instant.fromEpochMilliseconds(request.reminderEpochMillis)
        val time = timestamp.toLocalDateTime(calendar.timeZone)
        val reminder = CalendarReminder(
            campaignName = request.campaignName,
            dayStartEpochMillis = calendar.startOfDay(time.date).toEpochMilliseconds(),
            alarmMinuteOfDay = time.hour * MINUTES_PER_HOUR + time.minute,
        )
        val identifier = when (val creation = scheduler.addReminderOrFailure(reminder)) {
            is CalendarReminderCreation.Created -> creation.eventIdentifier
            CalendarReminderCreation.NoWritableCalendar ->
                return CampaignReminderOutcome(notice = CampaignNotice.CALENDAR_UNAVAILABLE)
            CalendarReminderCreation.Failed ->
                return CampaignReminderOutcome(notice = CampaignNotice.REMINDER_CREATION_FAILED)
        }
        val link = CampaignReminderLink(request.campaignId, identifier, timestamp)
        val saved = edits.saveReminderLink(link)
        if (saved is PersistenceResult.Failure) {
            scheduler.removeReminderOrFailure(identifier)
            return CampaignReminderOutcome(
                notice = CampaignNotice.REMINDER_CREATION_FAILED,
                failureCode = saved.failure.faultCode,
            )
        }
        val isOldEventRemoved =
            previousEventIdentifier == null || scheduler.removeReminderOrFailure(previousEventIdentifier)
        return CampaignReminderOutcome(
            link = link,
            notice = if (isOldEventRemoved) null else CampaignNotice.OLD_REMINDER_REMOVAL_FAILED,
        )
    }

    /**
     * 移除事件與保存的識別碼；事件移除失敗時照常清除識別碼
     *
     * @param campaignId 開團的識別碼
     * @param eventIdentifier 要移除的事件
     * @return 識別碼清除的結果
     */
    suspend fun remove(campaignId: String, eventIdentifier: String): CampaignReminderOutcome {
        scheduler.removeReminderOrFailure(eventIdentifier)
        val removed = edits.removeReminderLink(campaignId)
        if (removed is PersistenceResult.Failure) {
            return CampaignReminderOutcome(
                notice = CampaignNotice.REMINDER_LINK_REMOVAL_FAILED,
                failureCode = removed.failure.faultCode,
            )
        }
        return CampaignReminderOutcome(isLinkRemoved = true)
    }

    /**
     * 刪除開團，接著移除它的行事曆事件
     *
     * @param campaignId 要刪除的開團識別碼
     * @return 開團是否已刪除，以及事件是否已移除
     */
    suspend fun deleteCampaign(campaignId: String): CampaignDeletion {
        val eventIdentifier = when (val removal = edits.removeCampaign(campaignId)) {
            is PersistenceResult.Failure -> return CampaignDeletion.Failed(removal.failure.faultCode)
            is PersistenceResult.Success -> removal.value
        }
        val isEventRemoved = eventIdentifier == null || scheduler.removeReminderOrFailure(eventIdentifier)
        return CampaignDeletion.Removed(isEventRemoved)
    }

    /** 換算提示時間用的常數 */
    private companion object {

        /** 一小時的分鐘數 */
        const val MINUTES_PER_HOUR = 60
    }
}
