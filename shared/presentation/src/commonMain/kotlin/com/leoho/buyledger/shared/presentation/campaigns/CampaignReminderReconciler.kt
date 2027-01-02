package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.addReminderOrFailure
import com.leoho.buyledger.shared.capabilities.removeReminderOrFailure
import com.leoho.buyledger.shared.capabilities.requestAccessOrDenied
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.ReminderLinkSaveOutcome
import com.leoho.buyledger.shared.presentation.faultCode
import kotlinx.datetime.toLocalDateTime
import kotlin.time.Instant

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
internal fun reminderAction(request: CampaignReminderRequest, link: CampaignReminderLink?): CampaignReminderAction {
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
 * @property notice 要告知使用者的事；沒有時為 `null`
 * @property failureCode 資料讀寫失敗時記進 log 的代碼
 * @property change 全部完成的改變；沒有改到提醒或有任何一步失敗時為 `null`
 */
internal data class CampaignReminderOutcome(
    val notice: CampaignNotice? = null,
    val failureCode: String? = null,
    val change: CampaignReminderChange? = null,
)

/** 刪除開團的結果 */
internal sealed interface CampaignDeletion {

    /**
     * 開團已經不在
     *
     * @property name 這次移除的開團在資料庫裡的名稱；別處已經先刪除，這次沒有移除任何資料時為 `null`
     * @property isEventRemoved 行事曆事件是否已移除；沒有提醒時為 `true`
     */
    data class Removed(val name: String?, val isEventRemoved: Boolean) : CampaignDeletion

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
 * [reconcile] 與 [deleteCampaign] 依 [turns] 的順序，同一個開團逐一執行
 *
 * 會寫入的函式只能在寫入副作用內呼叫，事件與識別碼才不會只完成一半
 *
 * @property edits 開團與提醒的讀寫
 * @property scheduler 系統行事曆
 * @property turns 每個開團的先後
 */
internal class CampaignReminderReconciler(
    private val edits: CampaignEdits,
    private val scheduler: CalendarReminderScheduler,
    private val turns: CampaignTurns,
) {

    /**
     * 依儲存後的提醒設定建立、重建或移除事件
     *
     * 需要詢問權限時先詢問再排隊；輪到時才讀目前的開團與提醒決定要做的事，另一個視窗剛存下的提醒才看得到
     *
     * @param request 儲存後的提醒設定
     * @param calendarSource 裝置曆法設定的來源
     * @return 處理的結果
     */
    suspend fun reconcile(
        request: CampaignReminderRequest,
        calendarSource: LedgerCalendarSource,
    ): CampaignReminderOutcome {
        val askedAccess = askAccessIfNeeded(request)
        return turns.inTurn(request.campaignId) { reconcileInTurn(request, calendarSource, askedAccess) }
    }

    /**
     * 建立事件並保存識別碼；重建時新識別碼保存成功後才移除舊事件
     *
     * 識別碼沒有保存成功時移除剛建立的事件，舊事件與舊識別碼保持不變；開團在建立事件途中被刪除時也不保存識別碼，
     * 舊事件由刪除的那一方移除
     *
     * @param request 要建立提醒的開團
     * @param previousEventIdentifier 要被取代的舊事件；第一次建立時為 `null`
     * @param calendar 決定提醒是哪一天、幾點的日曆
     * @return 失敗的種類或完成的改變；開團途中被刪除而且事件已收回時是空的結果
     */
    suspend fun create(
        request: CampaignReminderRequest,
        previousEventIdentifier: String?,
        calendar: LedgerCalendar,
    ): CampaignReminderOutcome {
        val timestamp = Instant.fromEpochMilliseconds(request.reminderEpochMillis)
        val time = timestamp.toLocalDateTime(calendar.timeZone)
        val reminder = CalendarReminder(
            campaignId = request.campaignId,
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
        when (val saved = edits.saveReminderLink(link)) {
            is PersistenceResult.Failure -> {
                scheduler.removeReminderOrFailure(request.campaignId, identifier)
                return CampaignReminderOutcome(
                    notice = CampaignNotice.REMINDER_CREATION_FAILED,
                    failureCode = saved.failure.faultCode,
                )
            }

            is PersistenceResult.Success -> if (saved.value == ReminderLinkSaveOutcome.CampaignMissing) {
                val isRemoved = scheduler.removeReminderOrFailure(request.campaignId, identifier)
                return CampaignReminderOutcome(
                    notice = if (isRemoved) null else CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED,
                )
            }
        }
        val isOldEventRemoved = previousEventIdentifier == null ||
            scheduler.removeReminderOrFailure(request.campaignId, previousEventIdentifier)
        if (!isOldEventRemoved) return CampaignReminderOutcome(notice = CampaignNotice.OLD_REMINDER_REMOVAL_FAILED)
        return CampaignReminderOutcome(
            change = if (previousEventIdentifier == null) {
                CampaignReminderChange.ADDED
            } else {
                CampaignReminderChange.UPDATED
            },
        )
    }

    /**
     * 移除事件與保存的識別碼；事件移除失敗時照常清除識別碼，並告知使用者自行刪除
     *
     * @param campaignId 開團的識別碼
     * @param eventIdentifier 要移除的事件
     * @return 失敗的種類或完成的改變；事件原本就不在時也算移除完成
     */
    suspend fun remove(campaignId: String, eventIdentifier: String): CampaignReminderOutcome {
        val isEventRemoved = scheduler.removeReminderOrFailure(campaignId, eventIdentifier)
        val removed = edits.removeReminderLink(campaignId)
        if (removed is PersistenceResult.Failure) {
            return CampaignReminderOutcome(
                notice = CampaignNotice.REMINDER_LINK_REMOVAL_FAILED,
                failureCode = removed.failure.faultCode,
            )
        }
        if (!isEventRemoved) return CampaignReminderOutcome(notice = CampaignNotice.REMINDER_EVENT_REMOVAL_FAILED)
        return CampaignReminderOutcome(change = CampaignReminderChange.REMOVED)
    }

    /**
     * 刪除開團，接著移除它的行事曆事件；和同一個開團的提醒要求排隊
     *
     * @param campaignId 要刪除的開團識別碼
     * @return 開團是否已刪除、實際移除的名稱，以及事件是否已移除
     */
    suspend fun deleteCampaign(campaignId: String): CampaignDeletion = turns.inTurn(campaignId) {
        when (val removal = edits.removeCampaign(campaignId)) {
            is PersistenceResult.Failure -> CampaignDeletion.Failed(removal.failure.faultCode)

            is PersistenceResult.Success -> {
                val eventIdentifier = removal.value?.eventIdentifier
                val isEventRemoved =
                    eventIdentifier == null || scheduler.removeReminderOrFailure(campaignId, eventIdentifier)
                CampaignDeletion.Removed(removal.value?.name, isEventRemoved)
            }
        }
    }

    /**
     * 要建立事件而且還沒詢問過權限時詢問使用者
     *
     * 在排隊之前呼叫：系統對話框可能停很久，不可以擋住其他視窗
     *
     * @param request 儲存後的提醒設定
     * @return 詢問之後的權限；不需要詢問時為 `null`
     */
    private suspend fun askAccessIfNeeded(request: CampaignReminderRequest): CalendarAccess? {
        if (!request.wantsReminder || scheduler.access() != CalendarAccess.NOT_DETERMINED) return null
        val link = (edits.fetchCurrentReminderLink(request.campaignId) as? PersistenceResult.Success)?.value
        if (reminderAction(request, link) == CampaignReminderAction.NONE) return null
        return scheduler.requestAccessOrDenied()
    }

    /**
     * 在排隊內讀取目前的開團與提醒，再處理
     *
     * @param request 儲存後的提醒設定
     * @param calendarSource 裝置曆法設定的來源
     * @param askedAccess 排隊之前詢問到的權限；沒有詢問時為 `null`
     * @return 處理的結果
     */
    private suspend fun reconcileInTurn(
        request: CampaignReminderRequest,
        calendarSource: LedgerCalendarSource,
        askedAccess: CalendarAccess?,
    ): CampaignReminderOutcome {
        val campaigns = when (val result = edits.fetchCurrentCampaigns()) {
            is PersistenceResult.Failure -> return readFailure(request, result.failure)
            is PersistenceResult.Success -> result.value
        }
        // 開團已經刪除時，它的事件由刪除的那一方移除
        val campaign = campaigns.firstOrNull { it.id == request.campaignId } ?: return CampaignReminderOutcome()
        val link = when (val result = edits.fetchCurrentReminderLink(request.campaignId)) {
            is PersistenceResult.Failure -> return readFailure(request, result.failure)
            is PersistenceResult.Success -> result.value
        }
        // 事件標題用目前儲存的名稱，排隊期間可能又改了名
        val current = request.copy(campaignName = campaign.name)
        val action = reminderAction(current, link)
        if (action == CampaignReminderAction.NONE) return CampaignReminderOutcome()
        if (action == CampaignReminderAction.REMOVE && link != null) {
            return remove(request.campaignId, link.eventIdentifier)
        }
        // 排隊之前沒有詢問代表已經決定過權限，系統直接回覆
        val access = askedAccess ?: scheduler.requestAccessOrDenied()
        return createWithAccess(current, link?.eventIdentifier, access, calendarSource)
    }

    /**
     * 有權限時依裝置目前的曆法建立事件
     *
     * @param request 要建立提醒的開團
     * @param previousEventIdentifier 要被取代的舊事件；第一次建立時為 `null`
     * @param access 詢問之後的權限
     * @param calendarSource 裝置曆法設定的來源
     * @return 失敗的種類或完成的改變
     */
    private suspend fun createWithAccess(
        request: CampaignReminderRequest,
        previousEventIdentifier: String?,
        access: CalendarAccess,
        calendarSource: LedgerCalendarSource,
    ): CampaignReminderOutcome {
        when (access) {
            CalendarAccess.GRANTED -> Unit

            CalendarAccess.RESTRICTED ->
                return CampaignReminderOutcome(notice = CampaignNotice.CALENDAR_ACCESS_RESTRICTED)

            CalendarAccess.DENIED, CalendarAccess.NOT_DETERMINED ->
                return CampaignReminderOutcome(notice = CampaignNotice.CALENDAR_ACCESS_DENIED)
        }
        val settings = calendarSource.current()
        val calendar = LedgerCalendar.from(settings.timeZoneId, settings.firstWeekday)
            ?: return CampaignReminderOutcome(
                notice = CampaignNotice.REMINDER_CREATION_FAILED,
                failureCode = "InvalidCalendar",
            )
        return create(request, previousEventIdentifier, calendar)
    }

    /**
     * 讀不到目前的資料時的結果
     *
     * @param request 儲存後的提醒設定
     * @param failure 讀取失敗的原因
     * @return 依使用者要的是建立或移除提醒回報
     */
    private fun readFailure(request: CampaignReminderRequest, failure: PersistenceFailure): CampaignReminderOutcome =
        CampaignReminderOutcome(notice = request.failureNotice, failureCode = failure.faultCode)

    /** 換算提示時間用的常數 */
    private companion object {

        /** 一小時的分鐘數 */
        const val MINUTES_PER_HOUR = 60
    }
}
