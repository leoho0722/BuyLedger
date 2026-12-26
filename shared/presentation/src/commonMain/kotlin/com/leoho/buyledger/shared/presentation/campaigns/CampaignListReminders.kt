package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.Next

/** 清單轉移的結果 */
private typealias ReminderNext = Next<CampaignListState, CampaignListIntent, CampaignListOutput>

/**
 * 清單處理行事曆提醒的部分
 *
 * 每個要求各啟動一次寫入，同一個開團的先後由 [CampaignReminderQueue] 決定，清單關閉後排隊中的要求照常處理
 *
 * @property reconciler 建立、重建與移除事件
 * @property calendarSource 裝置曆法設定的來源
 */
internal class CampaignListReminders(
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
        is CampaignReminderRequest.RemovalFailed ->
            Next(state.copy(notice = CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED))
        is CampaignReminderRequest.Saved -> Next(state, effects = listOf(reconcile(request)))
    }

    /**
     * 依目前儲存的資料建立、重建或移除事件；清單關閉後仍做完
     *
     * @param request 儲存後的提醒設定
     * @return 寫入副作用
     */
    private fun reconcile(request: CampaignReminderRequest.Saved): Effect<CampaignListIntent> {
        val failureNotice = if (request.wantsReminder) {
            CampaignNotice.REMINDER_CREATION_FAILED
        } else {
            CampaignNotice.REMINDER_LINK_REMOVAL_FAILED
        }
        return Effect.Commit<CampaignListIntent>(
            key = CampaignListEffectKey.REMINDER,
            failureIntent = ReminderFinished(failureNotice),
        ) {
            result(reconciler.reconcile(request, calendarSource))
        }
    }

    /**
     * 把提醒寫入的結果轉成寫入副作用的結果
     *
     * @param outcome 提醒寫入的結果
     * @return 需要告知使用者時視為失敗，清單關閉後同樣會告知
     */
    private fun result(outcome: CampaignReminderOutcome): CommitResult<CampaignListIntent> {
        val intent = ReminderFinished(outcome.notice)
        val notice = outcome.notice
        // 沒有取得權限時什麼都沒有寫入，清單關閉後不算寫入失敗
        val isAccessNotice = notice == CampaignNotice.CALENDAR_ACCESS_DENIED ||
            notice == CampaignNotice.CALENDAR_ACCESS_RESTRICTED
        if (notice == null || isAccessNotice) return CommitResult.Completed(intent)
        return CommitResult.Failed(intent, outcome.failureCode ?: notice.name)
    }
}
