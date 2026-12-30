package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * 處理開團的行事曆提醒，並保留要告知使用者的結果
 *
 * 整個 App 共用一個實例，只在主執行緒使用。同一個開團的提醒與刪除依序執行，兩個視窗同時要求時才不會建立兩個事件；
 * 結果留到開團清單收取為止，每個結果只交給一個清單
 *
 * @property runtime 所有 Store 共用的執行環境
 * @param edits 開團與提醒的讀寫
 * @param scheduler 系統行事曆
 * @property calendarSource 裝置曆法設定的來源
 */
public class CampaignReminderQueue(
    private val runtime: StoreRuntime,
    edits: CampaignEdits,
    scheduler: CalendarReminderScheduler,
    private val calendarSource: LedgerCalendarSource,
) {

    /** 每個開團的先後 */
    private val turns = CampaignTurns()

    /** 還沒告知的結果與正在收取的清單 */
    private val board = MutableStateFlow(Board())

    /** 寫入系統行事曆的部分；清單與詳情刪除開團時也用它，和提醒的要求排在同一個順序 */
    internal val reconciler = CampaignReminderReconciler(edits, scheduler, turns)

    /** 有工作正在處理或等待的開團數量，供測試確認 */
    internal val activeCampaignCount: Int
        get() = turns.activeCampaignCount

    /**
     * 依儲存後的提醒設定建立、重建或移除事件；立刻返回，要求的畫面關閉後照常做完
     *
     * 開團寫入成功後，在同一個寫入副作用內呼叫
     *
     * @param request 儲存後的提醒設定
     * @param windowId 提出要求的視窗
     */
    internal fun request(request: CampaignReminderRequest, windowId: String) {
        runtime.commitScope.launch {
            val outcome = try {
                reconciler.reconcile(request, calendarSource)
            } catch (exception: Exception) {
                // 寫入的 scope 不會取消，所以取消例外也算失敗
                report(StoreFaultKind.EFFECT_FAILED, "${exception::class.simpleName}")
                CampaignReminderOutcome(notice = request.failureNotice)
            }
            val notice = outcome.notice ?: return@launch
            hold(PendingNotice(windowId, notice), outcome.failureCode)
        }
    }

    /**
     * 開團已刪除，但行事曆事件沒有移除成功
     *
     * @param windowId 刪除開團的視窗
     */
    internal fun reportReminderRemovalFailure(windowId: String) {
        hold(PendingNotice(windowId, CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED), failureCode = null)
    }

    /**
     * 依完成的順序收取要告知使用者的結果，直到呼叫端被取消
     *
     * 收取同一個視窗的結果；提出要求的視窗沒有清單在收取時，由其他視窗的清單代收
     *
     * @param windowId 清單所屬的視窗
     * @param receive 處理一個結果，返回之後才收取下一個；要立刻處理，不可以先等待
     * @throws CancellationException 呼叫端被取消時；還沒取出的結果留給下一個清單
     */
    internal suspend fun receiveNotices(windowId: String, receive: suspend (CampaignNotice) -> Unit) {
        board.update { it.copy(windowIds = it.windowIds + windowId) }
        try {
            while (true) {
                board.first { it.nextFor(windowId) != null }
                // 等到之後可能已經交給另一個清單，以現在的內容為準
                val next = board.value.nextFor(windowId) ?: continue
                board.update { it.copy(notices = it.notices - next) }
                receive(next.notice)
            }
        } finally {
            board.update { it.copy(windowIds = it.windowIds - windowId) }
        }
    }

    /**
     * 保留一個結果，等清單收取
     *
     * @param pending 要保留的結果
     * @param failureCode 資料讀寫失敗的代碼；沒有時為 `null`
     */
    private fun hold(pending: PendingNotice, failureCode: String?) {
        // 清單建立之前行程就結束時不會再告知，留下紀錄
        if (board.value.windowIds.isEmpty() && !pending.notice.isAccessNotice) {
            report(StoreFaultKind.LATE_COMMIT_FAILED, failureCode ?: pending.notice.name)
        }
        board.update { it.copy(notices = it.notices + pending) }
    }

    /**
     * 回報一個錯誤，開頭加上類別名稱
     *
     * @param kind 錯誤的種類
     * @param detail 失敗的種類；不可含例外的訊息與使用者資料
     */
    private fun report(kind: StoreFaultKind, detail: String) {
        runtime.faultReporter.report(kind, "CampaignReminderQueue：$detail")
    }

    /**
     * 等待告知的結果
     *
     * @property windowId 提出要求的視窗
     * @property notice 要告知使用者的事
     */
    private data class PendingNotice(val windowId: String, val notice: CampaignNotice)

    /**
     * 結果與收取者
     *
     * @property notices 還沒告知的結果，依完成順序排列
     * @property windowIds 正在收取的清單所屬的視窗，每個清單一筆
     */
    private data class Board(
        val notices: List<PendingNotice> = emptyList(),
        val windowIds: List<String> = emptyList(),
    ) {

        /**
         * 一個清單接下來要收取的結果
         *
         * @param windowId 清單所屬的視窗
         * @return 沒有要由它收取的結果時為 `null`
         */
        fun nextFor(windowId: String): PendingNotice? =
            notices.firstOrNull { it.windowId == windowId || it.windowId !in windowIds }
    }
}

/** 是否為沒有取得權限；什麼都沒有寫入，不算寫入失敗 */
private val CampaignNotice.isAccessNotice: Boolean
    get() = this == CampaignNotice.CALENDAR_ACCESS_DENIED || this == CampaignNotice.CALENDAR_ACCESS_RESTRICTED
