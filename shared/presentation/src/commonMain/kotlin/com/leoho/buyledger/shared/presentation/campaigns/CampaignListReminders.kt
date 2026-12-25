package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.requestAccessOrDenied
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.Next

/** 清單轉移的結果 */
private typealias ReminderNext = Next<CampaignListState, CampaignListIntent, CampaignListOutput>

/**
 * 清單處理行事曆提醒的部分
 *
 * 同一個開團一次只處理一個要求，處理中收到的要求等完成後再處理，才不會建立兩個事件
 *
 * @property scheduler 系統行事曆
 * @property reconciler 建立、重建與移除事件
 * @property calendarSource 裝置曆法設定的來源
 */
internal class CampaignListReminders(
    private val scheduler: CalendarReminderScheduler,
    private val reconciler: CampaignReminderReconciler,
    private val calendarSource: LedgerCalendarSource,
) {

    /**
     * 處理表單或詳情送來的要求
     *
     * @param state 目前的狀態
     * @param request 提醒要求
     * @return 新的狀態與要啟動的副作用
     */
    fun request(state: CampaignListState, request: CampaignReminderRequest): ReminderNext = when (request) {
        is CampaignReminderRequest.RemovalFailed -> Next(
            state.copy(
                notice = CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED,
                inputs = state.inputs.copy(
                    reminderLinks = state.inputs.reminderLinks - request.campaignId,
                    pendingReminders = state.inputs.pendingReminders - request.campaignId,
                ),
            ),
        )
        is CampaignReminderRequest.Saved -> if (request.campaignId in state.inputs.busyReminderIds) {
            // 事件標題還是最早那次改名前的名稱，只留最新要求的名稱會看不出要重建
            val previousName = state.inputs.pendingReminders[request.campaignId]?.previousName ?: request.previousName
            val latest = request.campaignId to request.copy(previousName = previousName)
            Next(state.copy(inputs = state.inputs.copy(pendingReminders = state.inputs.pendingReminders + latest)))
        } else {
            start(state, request)
        }
    }

    /**
     * 權限詢問完成
     *
     * @param state 目前的狀態
     * @param request 要建立提醒的開團
     * @param access 詢問之後的權限
     * @return 取得權限時啟動建立提醒的寫入，否則顯示原因
     */
    fun accessResolved(
        state: CampaignListState,
        request: CampaignReminderRequest.Saved,
        access: CalendarAccess,
    ): ReminderNext = when (access) {
        CalendarAccess.GRANTED -> create(state, request)
        CalendarAccess.RESTRICTED -> finished(
            state,
            ReminderFinished(request.campaignId, notice = CampaignNotice.CALENDAR_ACCESS_RESTRICTED),
        )
        CalendarAccess.DENIED, CalendarAccess.NOT_DETERMINED -> finished(
            state,
            ReminderFinished(request.campaignId, notice = CampaignNotice.CALENDAR_ACCESS_DENIED),
        )
    }

    /**
     * 更新保存的提醒與通知，再處理同一個開團等待中的要求
     *
     * @param state 目前的狀態
     * @param result 處理的結果
     * @return 新的狀態與下一個要求的副作用
     */
    fun finished(state: CampaignListState, result: ReminderFinished): ReminderNext {
        val id = result.campaignId
        val link = result.link
        val links = when {
            link != null -> state.inputs.reminderLinks + (id to link)
            result.isLinkRemoved -> state.inputs.reminderLinks - id
            else -> state.inputs.reminderLinks
        }
        val pending = state.inputs.pendingReminders[id]
        val next = state.copy(
            notice = result.notice ?: state.notice,
            inputs = state.inputs.copy(
                reminderLinks = links,
                busyReminderIds = state.inputs.busyReminderIds - id,
                pendingReminders = state.inputs.pendingReminders - id,
            ),
        )
        return if (pending == null) Next(next) else start(next, pending)
    }

    /**
     * 依目前的提醒決定要做的事
     *
     * @param state 目前的狀態
     * @param request 儲存後的提醒設定
     * @return 建立事件前先詢問權限，移除直接寫入
     */
    private fun start(state: CampaignListState, request: CampaignReminderRequest.Saved): ReminderNext {
        val link = state.inputs.reminderLinks[request.campaignId]
        val action = reminderAction(request, link)
        if (action == CampaignReminderAction.NONE) return Next(state)

        val busy = state.inputs.busyReminderIds + request.campaignId
        val next = state.copy(inputs = state.inputs.copy(busyReminderIds = busy))
        val effect = if (action == CampaignReminderAction.REMOVE && link != null) {
            remove(request.campaignId, link.eventIdentifier)
        } else {
            requestAccess(request)
        }
        return Next(next, effects = listOf(effect))
    }

    /**
     * 取得權限後建立事件；詢問期間提醒可能已經改變，以目前的提醒重新決定
     *
     * @param state 目前的狀態
     * @param request 儲存後的提醒設定
     * @return 啟動建立提醒的寫入
     */
    private fun create(state: CampaignListState, request: CampaignReminderRequest.Saved): ReminderNext {
        val link = state.inputs.reminderLinks[request.campaignId]
        val action = reminderAction(request, link)
        if (action != CampaignReminderAction.CREATE && action != CampaignReminderAction.REBUILD) {
            return finished(state, ReminderFinished(request.campaignId))
        }
        return Next(state, effects = listOf(createEffect(request, link?.eventIdentifier)))
    }

    /**
     * 詢問行事曆權限
     *
     * @param request 要建立提醒的開團
     * @return 詢問的副作用
     */
    private fun requestAccess(request: CampaignReminderRequest.Saved): Effect<CampaignListIntent> =
        Effect.Run<CampaignListIntent>(
            key = CampaignListEffectKey.REMINDER_ACCESS,
            cancelInFlight = false,
            failureIntent = ReminderAccessResolved(request, CalendarAccess.DENIED),
        ) {
            emit(ReminderAccessResolved(request, scheduler.requestAccessOrDenied()))
        }

    /**
     * 建立事件並保存識別碼
     *
     * @param request 要建立提醒的開團
     * @param previousEventIdentifier 要被取代的舊事件；第一次建立時為 `null`
     * @return 寫入副作用
     */
    private fun createEffect(
        request: CampaignReminderRequest.Saved,
        previousEventIdentifier: String?,
    ): Effect<CampaignListIntent> {
        val failed = ReminderFinished(request.campaignId, notice = CampaignNotice.REMINDER_CREATION_FAILED)
        return Effect.Commit<CampaignListIntent>(key = CampaignListEffectKey.REMINDER, failureIntent = failed) {
            val settings = calendarSource.current()
            val calendar = LedgerCalendar.from(settings.timeZoneId, settings.firstWeekday)
            if (calendar == null) {
                CommitResult.Failed(failed, "InvalidCalendar")
            } else {
                result(request.campaignId, reconciler.create(request, previousEventIdentifier, calendar))
            }
        }
    }

    /**
     * 移除事件與識別碼
     *
     * @param campaignId 開團的識別碼
     * @param eventIdentifier 要移除的事件
     * @return 寫入副作用
     */
    private fun remove(campaignId: String, eventIdentifier: String): Effect<CampaignListIntent> =
        Effect.Commit<CampaignListIntent>(
            key = CampaignListEffectKey.REMINDER,
            failureIntent = ReminderFinished(campaignId, notice = CampaignNotice.REMINDER_LINK_REMOVAL_FAILED),
        ) {
            result(campaignId, reconciler.remove(campaignId, eventIdentifier))
        }

    /**
     * 把提醒寫入的結果轉成寫入副作用的結果
     *
     * @param campaignId 開團的識別碼
     * @param outcome 提醒寫入的結果
     * @return 需要告知使用者時視為失敗，清單關閉後同樣會告知
     */
    private fun result(campaignId: String, outcome: CampaignReminderOutcome): CommitResult<CampaignListIntent> {
        val intent = ReminderFinished(campaignId, outcome.link, outcome.isLinkRemoved, outcome.notice)
        val notice = outcome.notice ?: return CommitResult.Completed(intent)
        return CommitResult.Failed(intent, outcome.failureCode ?: notice.name)
    }
}
