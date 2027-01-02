package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.LateFailureNotice
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.reloadLedger
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.observeEnvironment
import com.leoho.buyledger.shared.presentation.statistics.readLedgerMoment
import kotlin.time.Clock
import kotlin.time.Instant

/** 開團清單副作用的鍵 */
internal enum class CampaignListEffectKey : EffectKey {

    /** 訂閱訂單與開團的查詢，直到 Store 關閉 */
    OBSERVE_LEDGER,

    /** 訂閱 App 的環境事件，直到 Store 關閉 */
    OBSERVE_ENVIRONMENT,

    /** 計算清單；內容、篩選、分組或時間改變時取消上一次 */
    CALCULATE,

    /** 要求查詢重新讀取 */
    RELOAD,

    /** 自動停止收單的寫入 */
    AUTO_CLOSE,

    /** 刪除開團的寫入 */
    DELETE,

    /** 收取行事曆提醒的結果，直到 Store 關閉 */
    OBSERVE_REMINDERS,

    /** 開啟系統設定 */
    OPEN_SETTINGS,
}

/** 清單轉移的結果 */
private typealias ListNext = Next<CampaignListState, CampaignListIntent, CampaignListOutput>

/**
 * 開團清單的邏輯：訂閱帳本、分組、刪除、自動停止收單，並告知行事曆提醒的結果
 *
 * 開團第一次讀取成功後、回到前景與裝置時間大幅改變時評估自動停止收單，同一個本地日只評估一次
 *
 * 區段標題依據的時間只在畫面出現、重試、回到畫面補算、回到前景與裝置時間大幅改變時更新，資料、篩選或分組改變時沿用
 *
 * 所在的分頁離開畫面時，已經顯示的清單等回到畫面才重新計算；自動停止收單與提醒照常處理
 *
 * @property windowId 清單所屬的視窗
 * @param edits 開團的寫入
 * @property orders 全部訂單的查詢
 * @property campaigns 全部開團的查詢
 * @property settingsOpener 開啟系統設定
 * @param schedule 自動停止收單的評估紀錄
 * @property reminderQueue App 共用的行事曆提醒
 * @property environmentEvents App 共用的環境事件
 * @property clock 現在時間的來源
 * @property calendarSource 裝置曆法設定的來源
 * @property nameCollator 名稱的排序規則
 */
internal class CampaignListReducer(
    private val windowId: String,
    edits: CampaignEdits,
    private val orders: LedgerQuerySource<List<LedgerOrder>>,
    private val campaigns: LedgerQuerySource<List<Campaign>>,
    private val settingsOpener: SystemSettingsOpener,
    schedule: CampaignAutoCloseSchedule,
    private val reminderQueue: CampaignReminderQueue,
    private val environmentEvents: AppEnvironmentEventBus,
    private val clock: Clock,
    private val calendarSource: LedgerCalendarSource,
    private val nameCollator: NameCollator,
) : Reducer<CampaignListState, CampaignListIntent, CampaignListOutput> {

    /** 自動停止收單的寫入 */
    private val autoCloser = CampaignAutoCloser(edits, schedule, clock, calendarSource)

    /**
     * 還沒有讀到帳本的狀態
     *
     * @return 載入中，依日分組，不篩選
     */
    override fun initialState(): CampaignListState = CampaignListState(
        content = CampaignListContent.Loading,
        statusFilter = null,
        grouping = CampaignGrouping.DAY,
        deletionCandidate = null,
        notice = null,
        reminderFeedback = null,
        inputs = CampaignListInputs(),
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(state: CampaignListState, intent: CampaignListIntent): ListNext = when (intent) {
        ListStarted -> Next(state, effects = observeEverything())

        is ListLedgerReceived -> receiveLedger(state, intent.ledger)

        ListLoadFailed -> Next(afterFailure(state))

        ListEnvironmentChanged -> environmentChanged(state)

        is ListCalculated -> Next(
            state.copy(
                content = intent.content,
                inputs = state.inputs.copy(
                    calendarSettings = intent.calendarSettings,
                    referenceTime = Instant.fromEpochMilliseconds(intent.content.referenceEpochMillis),
                    tab = state.inputs.tab.finishingCatchUp(),
                ),
            ),
        )

        ListCalculationFailed ->
            Next(afterFailure(state.copy(inputs = state.inputs.copy(tab = state.inputs.tab.finishingCatchUp()))))

        AutoCloseFinished -> Next(state)

        AutoCloseFailed -> Next(state.copy(notice = CampaignNotice.AUTO_CLOSE_FAILED))

        is CampaignDeletionFinished -> deletionFinished(state, intent)

        is CampaignDeletionFailed -> Next(
            state.copy(
                notice = CampaignNotice.DELETE_FAILED,
                inputs = state.inputs.copy(deletingIds = state.inputs.deletingIds - intent.campaignId),
            ),
        )

        is ReminderNoticeReceived -> Next(withdrawingFeedback(state, intent.campaignId).copy(notice = intent.notice))

        is ReminderChangeReceived -> Next(showingFeedback(state, intent))

        is CampaignListIntent.ReminderFeedbackShown -> if (state.reminderFeedback?.sequence == intent.sequence) {
            Next(state.copy(reminderFeedback = null))
        } else {
            Next(state)
        }

        CampaignListIntent.ScreenAppeared -> refresh(state, isCatchUpRunning = state.inputs.tab.isCatchingUp)

        CampaignListIntent.RetryRequested -> refresh(state, isCatchUpRunning = false)

        is CampaignListIntent.TabVisibilityChanged -> changeVisibility(state, intent.isVisible)

        is CampaignListIntent.StatusFilterSelected -> recalculate(state.copy(statusFilter = intent.status))

        is CampaignListIntent.GroupingSelected -> recalculate(state.copy(grouping = intent.grouping))

        CampaignListIntent.CreateTapped -> navigate(state, Destination.CampaignForm(campaignId = null))

        is CampaignListIntent.EditRequested ->
            openExisting(state, intent.campaignId, Destination.CampaignForm(intent.campaignId))

        is CampaignListIntent.CampaignSelected ->
            openExisting(state, intent.campaignId, Destination.CampaignDetail(intent.campaignId))

        is CampaignListIntent.DeleteRequested -> requestDeletion(state, intent.campaignId)

        CampaignListIntent.DeleteConfirmed -> delete(state)

        CampaignListIntent.DeleteCancelled -> Next(state.copy(deletionCandidate = null))

        CampaignListIntent.NoticeDismissed -> Next(state.copy(notice = null))

        CampaignListIntent.OpenSettingsTapped -> Next(state.copy(notice = null), effects = listOf(openSettings()))
    }

    /**
     * 換上新的一次成功提示
     *
     * @param state 目前的狀態
     * @param intent 完成的改變與它的開團
     * @return 序號比上一次多一的提示
     */
    private fun showingFeedback(state: CampaignListState, intent: ReminderChangeReceived): CampaignListState {
        val sequence = state.inputs.reminderFeedbackCount + 1
        return state.copy(
            reminderFeedback = CampaignReminderFeedback(sequence, intent.change),
            inputs = state.inputs.copy(
                reminderFeedbackCampaignId = intent.campaignId,
                reminderFeedbackCount = sequence,
            ),
        )
    }

    /**
     * 收回一個開團還沒顯示完的成功提示；確認框關閉後會再顯示，內容已經不對時要先收回
     *
     * @param state 目前的狀態
     * @param campaignId 已經刪除或提醒沒有改好的開團；`null` 時不收回
     * @return 提示屬於別的開團時不變
     */
    private fun withdrawingFeedback(state: CampaignListState, campaignId: String?): CampaignListState =
        if (campaignId != null && campaignId == state.inputs.reminderFeedbackCampaignId) {
            state.copy(reminderFeedback = null)
        } else {
            state
        }

    /**
     * 剛剛從帳本消失的開團是成功提示的那一個時，它的識別碼；從詳情或其他視窗刪除時也看得出來
     *
     * @param state 收到新內容之前的狀態
     * @param ledger 新的內容
     * @return 開團還在，或之前就沒有讀到它時為 `null`
     */
    private fun deletedFeedbackCampaignId(state: CampaignListState, ledger: CampaignLedger): String? =
        state.inputs.reminderFeedbackCampaignId?.takeIf { id ->
            findCampaign(state, id) != null && ledger.campaigns.none { it.id == id }
        }

    /**
     * 讀到開團；第一次讀到時評估自動停止收單，訂單讀取失敗也照常評估
     *
     * @param state 目前的狀態
     * @param ledger 讀到的內容
     * @return 重新計算清單
     */
    private fun receiveLedger(state: CampaignListState, ledger: CampaignLedger): ListNext {
        val current = withdrawingFeedback(state, deletedFeedbackCampaignId(state, ledger))
        val calculated = recalculate(current.copy(inputs = current.inputs.copy(ledger = ledger)))
        if (state.inputs.ledger != null) return calculated
        return Next(calculated.state, effects = calculated.effects + autoClose())
    }

    /**
     * 回到前景或時間改變：以目前時間重新計算，開團讀到過時評估自動停止收單
     *
     * @param state 目前的狀態
     * @return 要啟動的副作用
     */
    private fun environmentChanged(state: CampaignListState): ListNext {
        val calculated = recalculate(forgetReferenceTime(state))
        if (state.inputs.ledger == null) return calculated
        return Next(calculated.state, effects = calculated.effects + autoClose())
    }

    /**
     * 以目前的內容重新計算清單
     *
     * @param state 目前的狀態
     * @return 開團還沒讀到時不計算；不在畫面上而且已經有清單時取消進行中的計算並記下略過
     */
    private fun recalculate(state: CampaignListState): ListNext {
        val ledger = state.inputs.ledger ?: return Next(state)
        if (!state.inputs.tab.isVisible && state.content is CampaignListContent.Loaded) {
            return Next(
                state.copy(inputs = state.inputs.copy(tab = state.inputs.tab.deferringCalculation())),
                effects = listOf(Effect.Cancel(CampaignListEffectKey.CALCULATE)),
            )
        }
        return Next(state, effects = listOf(calculate(ledger, state)))
    }

    /**
     * 所在的分頁顯示或離開畫面
     *
     * @param state 目前的狀態
     * @param isVisible 分頁是否在畫面上
     * @return 回到畫面而且離開期間略過了計算時，以目前的時間重新計算
     */
    private fun changeVisibility(state: CampaignListState, isVisible: Boolean): ListNext {
        val tab = state.inputs.tab
        val changed = state.copy(inputs = state.inputs.copy(tab = tab.changingVisibility(isVisible)))
        return if (isVisible && tab.isCalculationDeferred) {
            recalculate(forgetReferenceTime(changed))
        } else {
            Next(changed)
        }
    }

    /**
     * 畫面出現或重試
     *
     * @param state 目前的狀態
     * @param isCatchUpRunning 補算是否還在進行；是的話不重新啟動計算
     * @return 顯示讀取失敗或訂單讀取失敗時重新讀取，否則以目前的時間重新計算
     */
    private fun refresh(state: CampaignListState, isCatchUpRunning: Boolean): ListNext {
        val tab = state.inputs.tab.changingVisibility(isVisible = true)
        val refreshed = forgetReferenceTime(state.copy(inputs = state.inputs.copy(tab = tab)))
        val isFailed = state.content == CampaignListContent.Failed
        if (!isFailed && state.inputs.ledger?.isOrderReadFailed != true) {
            return recalculateUnlessRunning(refreshed, isCatchUpRunning)
        }
        val reload = reloadLedger<CampaignListIntent>(
            key = CampaignListEffectKey.RELOAD,
            sources = listOf(orders, campaigns),
            loadFailed = ListLoadFailed,
        )
        if (isFailed) return Next(refreshed.copy(content = CampaignListContent.Loading), effects = listOf(reload))
        // 訂單仍讀不到時沒有新的內容可以觸發計算，先以目前的時間更新標題
        val calculated = recalculateUnlessRunning(refreshed, isCatchUpRunning)
        return Next(calculated.state, effects = calculated.effects + reload)
    }

    /**
     * 沒有進行中的補算時重新計算清單
     *
     * @param state 目前的狀態
     * @param isCatchUpRunning 補算是否還在進行
     * @return 補算進行中時狀態不變
     */
    private fun recalculateUnlessRunning(state: CampaignListState, isCatchUpRunning: Boolean): ListNext =
        if (isCatchUpRunning) Next(state) else recalculate(state)

    /**
     * 讓下一次計算改用現在時間
     *
     * @param state 目前的狀態
     * @return 不含記錄時間的狀態
     */
    private fun forgetReferenceTime(state: CampaignListState): CampaignListState =
        state.copy(inputs = state.inputs.copy(referenceTime = null))

    /**
     * 讀取或計算失敗後的狀態
     *
     * @param state 目前的狀態
     * @return 已經有內容時保持不變，否則是讀取失敗
     */
    private fun afterFailure(state: CampaignListState): CampaignListState =
        if (state.content is CampaignListContent.Loaded) state else state.copy(content = CampaignListContent.Failed)

    /**
     * 開啟另一個畫面，狀態不變
     *
     * @param state 目前的狀態
     * @param destination 要開啟的畫面
     * @return 帶有導覽輸出的結果
     */
    private fun navigate(state: CampaignListState, destination: Destination): ListNext =
        Next(state, outputs = listOf(CampaignListOutput.Navigate(destination)))

    /**
     * 開團存在時開啟畫面
     *
     * @param state 目前的狀態
     * @param campaignId 開團的識別碼
     * @param destination 要開啟的畫面
     * @return 開團不存在時沒有輸出
     */
    private fun openExisting(
        state: CampaignListState,
        campaignId: String,
        destination: Destination,
    ): ListNext = if (findCampaign(state, campaignId) == null) Next(state) else navigate(state, destination)

    /**
     * 目前讀到的開團
     *
     * @param state 目前的狀態
     * @param campaignId 開團的識別碼
     * @return 找不到時為 `null`
     */
    private fun findCampaign(state: CampaignListState, campaignId: String): Campaign? = state.inputs.ledger
        ?.campaigns
        ?.firstOrNull { it.id == campaignId }

    /**
     * 詢問是否刪除
     *
     * @param state 目前的狀態
     * @param campaignId 開團的識別碼
     * @return 開團不存在或正在刪除時狀態不變
     */
    private fun requestDeletion(state: CampaignListState, campaignId: String): ListNext {
        val campaign = findCampaign(state, campaignId)
        if (campaign == null || campaignId in state.inputs.deletingIds) return Next(state)
        return Next(state.copy(deletionCandidate = CampaignDeletionCandidate(campaignId, campaign.name)))
    }

    /**
     * 使用者確認刪除
     *
     * @param state 目前的狀態
     * @return 沒有等待確認的開團時狀態不變
     */
    private fun delete(state: CampaignListState): ListNext {
        val candidate = state.deletionCandidate ?: return Next(state)
        val deletingIds = state.inputs.deletingIds + candidate.campaignId
        return Next(
            withdrawingFeedback(state, candidate.campaignId)
                .copy(deletionCandidate = null, inputs = state.inputs.copy(deletingIds = deletingIds)),
            effects = listOf(removeCampaign(candidate)),
        )
    }

    /**
     * 刪除完成
     *
     * @param state 目前的狀態
     * @param intent 刪除的結果
     * @return 這次有移除開團時通知父層，事件沒有移除時告知使用者
     */
    private fun deletionFinished(state: CampaignListState, intent: CampaignDeletionFinished): ListNext {
        val id = intent.campaignId
        val notice = if (intent.isEventRemoved) {
            state.notice
        } else {
            CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED
        }
        return Next(
            state.copy(
                notice = notice,
                inputs = state.inputs.copy(deletingIds = state.inputs.deletingIds - id),
            ),
            outputs = listOfNotNull(intent.name?.let(CampaignListOutput::CampaignDeleted)),
        )
    }

    /**
     * 訂閱清單需要的全部來源
     *
     * @return 三個訂閱的副作用
     */
    private fun observeEverything(): List<Effect<CampaignListIntent>> = listOf(
        observeCampaignLedger<CampaignListIntent>(
            key = CampaignListEffectKey.OBSERVE_LEDGER,
            orders = orders,
            campaigns = campaigns,
            loadFailed = ListLoadFailed,
            received = ::ListLedgerReceived,
        ),
        observeEnvironment<CampaignListIntent>(
            key = CampaignListEffectKey.OBSERVE_ENVIRONMENT,
            events = environmentEvents,
            changed = ListEnvironmentChanged,
        ),
        observeReminders(),
    )

    /**
     * 收取行事曆提醒要告知使用者的結果，包含清單建立之前就完成的
     *
     * @return 收取的副作用
     */
    private fun observeReminders(): Effect<CampaignListIntent> = Effect.Run<CampaignListIntent>(
        key = CampaignListEffectKey.OBSERVE_REMINDERS,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        reminderQueue.receiveResults(windowId) { result ->
            emit(
                when (result) {
                    is CampaignReminderResult.NeedsNotice -> ReminderNoticeReceived(result.campaignId, result.notice)
                    is CampaignReminderResult.Changed -> ReminderChangeReceived(result.campaignId, result.change)
                },
            )
        }
    }

    /**
     * 在計算用的派送器分組清單
     *
     * @param ledger 開團與訂單
     * @param state 提供篩選、分組與上一次曆法的狀態
     * @return 計算的副作用
     */
    private fun calculate(ledger: CampaignLedger, state: CampaignListState): Effect<CampaignListIntent> =
        Effect.Run<CampaignListIntent>(
            key = CampaignListEffectKey.CALCULATE,
            cancelInFlight = true,
            failureIntent = ListCalculationFailed,
        ) {
            val current = readLedgerMoment(clock, calendarSource, state.inputs.calendarSettings)
            if (current == null) {
                emit(ListCalculationFailed)
            } else {
                val referenceTime = state.inputs.referenceTime ?: current.now
                val moment = LedgerMoment(referenceTime, current.calendarSettings, current.calendar)
                val content = compute {
                    calculateCampaignList(ledger, state.statusFilter, state.grouping, moment, nameCollator)
                }
                emit(ListCalculated(content, moment.calendarSettings))
            }
        }

    /**
     * 自動停止收單的寫入；使用者沒有要求，關閉後才失敗時只記錄
     *
     * @return 寫入副作用
     */
    private fun autoClose(): Effect<CampaignListIntent> = Effect.Commit<CampaignListIntent>(
        key = CampaignListEffectKey.AUTO_CLOSE,
        failureIntent = AutoCloseFailed,
        lateFailure = LateFailureNotice.LOG_ONLY,
    ) {
        autoCloser.closeOverdue()
    }

    /**
     * 刪除開團與它的提醒事件
     *
     * @param candidate 要刪除的開團
     * @return 寫入副作用
     */
    private fun removeCampaign(candidate: CampaignDeletionCandidate): Effect<CampaignListIntent> {
        val failed = CampaignDeletionFailed(candidate.campaignId)
        return Effect.Commit<CampaignListIntent>(key = CampaignListEffectKey.DELETE, failureIntent = failed) {
            when (val deletion = reminderQueue.reconciler.deleteCampaign(candidate.campaignId)) {
                is CampaignDeletion.Failed -> CommitResult.Failed(failed, deletion.code)

                is CampaignDeletion.Removed -> {
                    val finished =
                        CampaignDeletionFinished(candidate.campaignId, deletion.name, deletion.isEventRemoved)
                    if (deletion.isEventRemoved) {
                        CommitResult.Completed(finished)
                    } else {
                        CommitResult.Failed(finished, "ReminderRemovalFailed")
                    }
                }
            }
        }
    }

    /**
     * 開啟本 App 的系統設定頁
     *
     * @return 開啟的副作用
     */
    private fun openSettings(): Effect<CampaignListIntent> = Effect.Run<CampaignListIntent>(
        key = CampaignListEffectKey.OPEN_SETTINGS,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        settingsOpener.open()
    }
}
