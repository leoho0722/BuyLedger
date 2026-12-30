package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.domain.isSettled
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.LateFailureNotice
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.faultCode
import com.leoho.buyledger.shared.presentation.observeLedger
import com.leoho.buyledger.shared.presentation.reloadLedger
import kotlin.time.Clock

/** 開團詳情副作用的鍵 */
internal enum class CampaignDetailEffectKey : EffectKey {

    /** 訂閱訂單與開團的查詢，直到 Store 關閉 */
    OBSERVE_LEDGER,

    /** 訂閱提醒的查詢，直到 Store 關閉 */
    OBSERVE_REMINDER_LINKS,

    /** 計算詳情；內容或篩選改變時取消上一次 */
    CALCULATE,

    /** 要求查詢重新讀取 */
    RELOAD,

    /** 變更狀態的寫入 */
    CHANGE_STATUS,

    /** 變更訂單收款狀態的寫入 */
    CHANGE_RECEIPT,

    /** 結團的寫入 */
    SETTLE,

    /** 刪除開團的寫入 */
    DELETE,

    /** 把沒有移除的行事曆事件交給清單告知 */
    REPORT_REMOVAL_FAILURE,
}

/** 詳情轉移的結果 */
private typealias DetailNext = Next<CampaignDetailState, CampaignDetailIntent, CampaignDetailOutput>

/**
 * 開團詳情的邏輯：訂閱開團、訂單與提醒，變更狀態與訂單的收款狀態、結團、刪除，開團消失時要求關閉
 *
 * @property windowId 詳情所屬的視窗
 * @property campaignId 要顯示的開團
 * @property isShowingUnpaidOnly 開啟時是否只顯示未收款
 * @property edits 開團的寫入
 * @property orderEdits 訂單收款狀態的寫入
 * @property orders 全部訂單的查詢
 * @property campaigns 全部開團的查詢
 * @property reminderLinks 提醒的查詢
 * @property reminderQueue App 共用的行事曆提醒
 * @property clock 結團日期的來源
 * @property nameCollator 名稱的排序規則
 */
internal class CampaignDetailReducer(
    private val windowId: String,
    private val campaignId: String,
    private val isShowingUnpaidOnly: Boolean,
    private val edits: CampaignEdits,
    private val orderEdits: OrderEdits,
    private val orders: LedgerQuerySource<List<LedgerOrder>>,
    private val campaigns: LedgerQuerySource<List<Campaign>>,
    private val reminderLinks: LedgerQuerySource<Map<String, CampaignReminderLink>>,
    private val reminderQueue: CampaignReminderQueue,
    private val clock: Clock,
    private val nameCollator: NameCollator,
) : Reducer<CampaignDetailState, CampaignDetailIntent, CampaignDetailOutput> {

    /**
     * 還沒有讀到帳本的狀態
     *
     * @return 載入中
     */
    override fun initialState(): CampaignDetailState = CampaignDetailState(
        content = CampaignDetailContent.Loading,
        isShowingUnpaidOnly = isShowingUnpaidOnly,
        confirmation = null,
        isWriting = false,
        notice = null,
        inputs = CampaignDetailInputs(),
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(state: CampaignDetailState, intent: CampaignDetailIntent): DetailNext = when (intent) {
        DetailStarted -> Next(state, effects = observeEverything())

        is DetailLedgerReceived -> receiveLedger(state, intent.ledger)

        DetailLoadFailed -> Next(afterFailure(state))

        is DetailLinksReceived -> recalculate(state.copy(inputs = state.inputs.copy(reminderLinks = intent.links)))

        DetailLinksFailed -> Next(state)

        is DetailCalculated -> Next(state.copy(content = intent.content))

        DetailCalculationFailed -> Next(afterFailure(state))

        DetailStatusSaved, DetailSettlementSaved -> Next(state.copy(isWriting = false))

        DetailStatusFailed -> Next(state.copy(isWriting = false, notice = CampaignNotice.STATUS_CHANGE_FAILED))

        DetailSettlementFailed -> Next(state.copy(isWriting = false, notice = CampaignNotice.SETTLEMENT_FAILED))

        is DetailReceiptFinished -> finishReceipt(state, intent)

        is DetailDeleted -> deleted(state, intent)

        DetailReminderRemovalFailureReported -> Next(state)

        DetailDeletionFailed -> closeIfMissing(
            Next(
                state.copy(
                    isWriting = false,
                    notice = CampaignNotice.DELETE_FAILED,
                    inputs = state.inputs.copy(isDeleting = false),
                ),
            ),
        )

        CampaignDetailIntent.RetryRequested -> retry(state)

        is CampaignDetailIntent.UnpaidOnlyToggled -> toggleUnpaidOnly(state, intent.isOn)

        is CampaignDetailIntent.StatusSelected -> selectStatus(state, intent.status)

        CampaignDetailIntent.SettleTapped -> settleTapped(state)

        CampaignDetailIntent.DeleteTapped -> confirm(state, CampaignConfirmationKind.DELETION)

        CampaignDetailIntent.ConfirmationAccepted -> accept(state)

        CampaignDetailIntent.ConfirmationCancelled -> Next(state.copy(confirmation = null))

        CampaignDetailIntent.EditTapped -> edit(state)

        is CampaignDetailIntent.ReceiptToggleTapped -> toggleReceipt(state, intent.orderId)

        CampaignDetailIntent.NoticeDismissed -> Next(state.copy(notice = null))
    }

    /**
     * 讀到開團
     *
     * @param state 目前的狀態
     * @param ledger 讀到的內容
     * @return 重新計算；開團已經不存在時要求關閉
     */
    private fun receiveLedger(state: CampaignDetailState, ledger: CampaignLedger): DetailNext =
        closeIfMissing(recalculate(state.copy(inputs = state.inputs.copy(ledger = ledger))))

    /**
     * 讀到過開團但找不到這一個時要求關閉一次；刪除中由刪除結果處理
     *
     * @param next 目前的轉移結果
     * @return 需要關閉時多一個輸出
     */
    private fun closeIfMissing(next: DetailNext): DetailNext {
        val state = next.state
        val inputs = state.inputs
        val isMissing = inputs.ledger != null && currentCampaign(state) == null
        if (!isMissing || inputs.isDeleting || inputs.isCloseRequested) return next
        return Next(
            state.copy(confirmation = null, inputs = inputs.copy(isCloseRequested = true)),
            effects = next.effects,
            outputs = next.outputs + CampaignDetailOutput.CloseRequested,
        )
    }

    /**
     * 目前讀到的這個開團
     *
     * @param state 目前的狀態
     * @return 還沒讀到或不存在時為 `null`
     */
    private fun currentCampaign(state: CampaignDetailState): Campaign? = state.inputs.ledger
        ?.campaigns
        ?.firstOrNull { it.id == campaignId }

    /**
     * 以目前的內容重新計算詳情
     *
     * @param state 目前的狀態
     * @return 還沒讀到這個開團時不計算
     */
    private fun recalculate(state: CampaignDetailState): DetailNext {
        val ledger = state.inputs.ledger
        val campaign = currentCampaign(state)
        if (ledger == null || campaign == null) return Next(state)
        return Next(state, effects = listOf(calculate(campaign, ledger, state)))
    }

    /**
     * 讀取或計算失敗後的狀態
     *
     * @param state 目前的狀態
     * @return 已經有內容時保持不變，否則是讀取失敗
     */
    private fun afterFailure(state: CampaignDetailState): CampaignDetailState =
        if (state.content is CampaignDetailContent.Loaded) {
            state
        } else {
            state.copy(content = CampaignDetailContent.Failed)
        }

    /**
     * 重新讀取
     *
     * @param state 目前的狀態
     * @return 開團與訂單都沒有讀取失敗時狀態不變
     */
    private fun retry(state: CampaignDetailState): DetailNext {
        val isFailed = state.content == CampaignDetailContent.Failed
        if (!isFailed && state.inputs.ledger?.isOrderReadFailed != true) return Next(state)
        val reload = reloadLedger<CampaignDetailIntent>(
            key = CampaignDetailEffectKey.RELOAD,
            sources = listOf(orders, campaigns, reminderLinks),
            loadFailed = DetailLoadFailed,
        )
        val next = if (isFailed) state.copy(content = CampaignDetailContent.Loading) else state
        return Next(next, effects = listOf(reload))
    }

    /**
     * 切換只看未收款
     *
     * @param state 目前的狀態
     * @param isOn 是否只顯示未收款
     * @return 重新計算並通知父層
     */
    private fun toggleUnpaidOnly(state: CampaignDetailState, isOn: Boolean): DetailNext {
        if (state.isShowingUnpaidOnly == isOn) return Next(state)
        val next = recalculate(state.copy(isShowingUnpaidOnly = isOn))
        return Next(
            next.state,
            effects = next.effects,
            outputs = listOf(CampaignDetailOutput.UnpaidOnlyChanged(isOn)),
        )
    }

    /**
     * 變更狀態
     *
     * @param state 目前的狀態
     * @param status 選擇的狀態
     * @return 狀態相同或寫入中時不寫入
     */
    private fun selectStatus(state: CampaignDetailState, status: CampaignStatus): DetailNext {
        val campaign = currentCampaign(state)
        if (state.isWriting || campaign == null || campaign.status == status) return Next(state)
        val effect = update(
            key = CampaignDetailEffectKey.CHANGE_STATUS,
            saved = DetailStatusSaved,
            failed = DetailStatusFailed,
        ) { if (it.status == status) null else it.copy(status = status) }
        return Next(state.copy(isWriting = true), effects = listOf(effect))
    }

    /**
     * 使用者點選結團
     *
     * @param state 目前的狀態
     * @return 已結團時忽略
     */
    private fun settleTapped(state: CampaignDetailState): DetailNext = if (currentCampaign(state)?.isSettled == true) {
        Next(state)
    } else {
        confirm(state, CampaignConfirmationKind.SETTLEMENT)
    }

    /**
     * 詢問是否執行
     *
     * @param state 目前的狀態
     * @param kind 要確認的操作
     * @return 寫入中或開團不存在時忽略
     */
    private fun confirm(state: CampaignDetailState, kind: CampaignConfirmationKind): DetailNext {
        val campaign = currentCampaign(state)
        if (state.isWriting || campaign == null) return Next(state)
        return Next(state.copy(confirmation = CampaignDetailConfirmation(kind, campaign.name)))
    }

    /**
     * 使用者確認操作
     *
     * @param state 目前的狀態
     * @return 啟動對應的寫入
     */
    private fun accept(state: CampaignDetailState): DetailNext {
        val confirmation = state.confirmation ?: return Next(state)
        val cleared = state.copy(confirmation = null)
        if (state.isWriting) return Next(cleared)
        return when (confirmation.kind) {
            CampaignConfirmationKind.SETTLEMENT -> {
                val effect = update(
                    key = CampaignDetailEffectKey.SETTLE,
                    saved = DetailSettlementSaved,
                    failed = DetailSettlementFailed,
                ) { if (it.isSettled) null else it.copy(settledDate = clock.now()) }
                Next(cleared.copy(isWriting = true), effects = listOf(effect))
            }

            CampaignConfirmationKind.DELETION -> Next(
                cleared.copy(isWriting = true, inputs = cleared.inputs.copy(isDeleting = true)),
                effects = listOf(remove()),
            )
        }
    }

    /**
     * 開啟編輯表單
     *
     * @param state 目前的狀態
     * @return 開團不存在時忽略
     */
    private fun edit(state: CampaignDetailState): DetailNext {
        if (currentCampaign(state) == null) return Next(state)
        val destination = Destination.CampaignForm(campaignId)
        return Next(state, outputs = listOf(CampaignDetailOutput.Navigate(destination)))
    }

    /**
     * 把訂單改成另一個收款狀態，畫面在資料庫變更後才更新
     *
     * @param state 目前的狀態
     * @param orderId 訂單編號
     * @return 找不到訂單或這筆訂單寫入中時不寫入
     */
    private fun toggleReceipt(state: CampaignDetailState, orderId: String): DetailNext {
        val inputs = state.inputs
        val order = inputs.ledger?.orders?.firstOrNull { it.id == orderId }
        if (order == null || orderId in inputs.receiptWritingOrderIds) return Next(state)
        val target = when (order.paymentReceiptStatus) {
            PaymentReceiptStatus.PENDING -> PaymentReceiptStatus.RECEIVED
            PaymentReceiptStatus.RECEIVED -> PaymentReceiptStatus.PENDING
        }
        val writing = inputs.copy(receiptWritingOrderIds = inputs.receiptWritingOrderIds + orderId)
        val write = updateReceiptStatus(orderEdits, SeenOrder(order.id, order.status), target)
        return Next(state.copy(inputs = writing), effects = listOf(write))
    }

    /**
     * 收款狀態的寫入結束
     *
     * @param state 目前的狀態
     * @param intent 寫入的結果
     * @return 這筆訂單可以再次變更；沒有變更時帶有通知
     */
    private fun finishReceipt(state: CampaignDetailState, intent: DetailReceiptFinished): DetailNext {
        val inputs = state.inputs
        val finished = inputs.copy(receiptWritingOrderIds = inputs.receiptWritingOrderIds - intent.orderId)
        return Next(state.copy(notice = intent.notice ?: state.notice, inputs = finished))
    }

    /**
     * 開團已刪除：沒有移除的事件交給清單告知，這次有移除開團時通知父層，再要求關閉
     *
     * @param state 目前的狀態
     * @param intent 刪除的結果
     * @return 帶有輸出的結果，維持寫入中不能再操作
     */
    private fun deleted(state: CampaignDetailState, intent: DetailDeleted): DetailNext = Next(
        state.copy(inputs = state.inputs.copy(isCloseRequested = true)),
        effects = if (intent.isEventRemoved) emptyList() else listOf(reportReminderRemovalFailure()),
        outputs = listOfNotNull(
            intent.name?.let { CampaignDetailOutput.CampaignDeleted(it) },
            CampaignDetailOutput.CloseRequested,
        ),
    )

    /**
     * 訂閱詳情需要的來源
     *
     * @return 兩個訂閱的副作用
     */
    private fun observeEverything(): List<Effect<CampaignDetailIntent>> = listOf(
        observeCampaignLedger<CampaignDetailIntent>(
            key = CampaignDetailEffectKey.OBSERVE_LEDGER,
            orders = orders,
            campaigns = campaigns,
            loadFailed = DetailLoadFailed,
            received = ::DetailLedgerReceived,
        ),
        observeLedger<Map<String, CampaignReminderLink>, CampaignDetailIntent>(
            key = CampaignDetailEffectKey.OBSERVE_REMINDER_LINKS,
            source = reminderLinks,
            loadFailed = DetailLinksFailed,
            received = ::DetailLinksReceived,
        ),
    )

    /**
     * 在計算用的派送器彙總訂單
     *
     * @param campaign 要顯示的開團
     * @param ledger 開團與訂單
     * @param state 提供提醒與篩選的狀態
     * @return 計算的副作用
     */
    private fun calculate(
        campaign: Campaign,
        ledger: CampaignLedger,
        state: CampaignDetailState,
    ): Effect<CampaignDetailIntent> = Effect.Run<CampaignDetailIntent>(
        key = CampaignDetailEffectKey.CALCULATE,
        cancelInFlight = true,
        failureIntent = DetailCalculationFailed,
    ) {
        val content = compute {
            calculateCampaignDetail(
                campaign,
                ledger,
                state.inputs.reminderLinks[campaign.id],
                state.isShowingUnpaidOnly,
                nameCollator,
            )
        }
        emit(DetailCalculated(content))
    }

    /**
     * 只改一個欄位的寫入：讀取目前的開團，以它為基底套用變更
     *
     * @param key 副作用的鍵
     * @param saved 寫入成功或不需要寫入時的意圖
     * @param failed 寫入失敗時的意圖
     * @param change 由目前的開團算出要寫入的內容；不需要改時回傳 `null`
     * @return 寫入副作用
     */
    private fun update(
        key: CampaignDetailEffectKey,
        saved: CampaignDetailIntent,
        failed: CampaignDetailIntent,
        change: (Campaign) -> Campaign?,
    ): Effect<CampaignDetailIntent> = Effect.Commit<CampaignDetailIntent>(key = key, failureIntent = failed) {
        write(saved, failed, change)
    }

    /**
     * [update] 的寫入內容
     *
     * @param saved 寫入成功或不需要寫入時的意圖
     * @param failed 寫入失敗時的意圖
     * @param change 由目前的開團算出要寫入的內容
     * @return 寫入的結果
     */
    private suspend fun write(
        saved: CampaignDetailIntent,
        failed: CampaignDetailIntent,
        change: (Campaign) -> Campaign?,
    ): CommitResult<CampaignDetailIntent> {
        val current = when (val read = edits.fetchCurrentCampaigns()) {
            is PersistenceResult.Failure -> return CommitResult.Failed(failed, read.failure.faultCode)
            is PersistenceResult.Success -> read.value
        }
        val base = current.firstOrNull { it.id == campaignId }
            ?: return CommitResult.Failed(failed, "CampaignRemovedElsewhere")
        val updated = change(base) ?: return CommitResult.Completed(saved)
        return when (val result = edits.saveCampaign(updated, base)) {
            is PersistenceResult.Failure -> CommitResult.Failed(failed, result.failure.faultCode)

            is PersistenceResult.Success -> when (result.value) {
                CampaignSaveOutcome.Saved -> CommitResult.Completed(saved)
                CampaignSaveOutcome.NameTaken -> CommitResult.Failed(failed, "CampaignNameTaken")
                is CampaignSaveOutcome.Conflict -> CommitResult.Failed(failed, "CampaignConflict")
            }
        }
    }

    /**
     * 刪除開團與它的提醒事件；詳情在途中關閉時，沒有移除的事件算成關閉後的失敗
     *
     * @return 寫入副作用
     */
    private fun remove(): Effect<CampaignDetailIntent> = Effect.Commit<CampaignDetailIntent>(
        key = CampaignDetailEffectKey.DELETE,
        failureIntent = DetailDeletionFailed,
    ) {
        when (val deletion = reminderQueue.reconciler.deleteCampaign(campaignId)) {
            is CampaignDeletion.Failed -> CommitResult.Failed(DetailDeletionFailed, deletion.code)

            is CampaignDeletion.Removed -> {
                val finished = DetailDeleted(deletion.name, deletion.isEventRemoved)
                if (deletion.isEventRemoved) {
                    CommitResult.Completed(finished)
                } else {
                    CommitResult.Failed(finished, "ReminderRemovalFailed")
                }
            }
        }
    }

    /**
     * 把沒有移除的事件交給清單告知；詳情接著就會關閉，所以用不會取消的副作用
     *
     * @return 不寫入帳本的寫入副作用
     */
    private fun reportReminderRemovalFailure(): Effect<CampaignDetailIntent> = Effect.Commit<CampaignDetailIntent>(
        key = CampaignDetailEffectKey.REPORT_REMOVAL_FAILURE,
        failureIntent = DetailReminderRemovalFailureReported,
        lateFailure = LateFailureNotice.LOG_ONLY,
    ) {
        reminderQueue.reportReminderRemovalFailure(windowId)
        CommitResult.Completed(DetailReminderRemovalFailureReported)
    }
}
