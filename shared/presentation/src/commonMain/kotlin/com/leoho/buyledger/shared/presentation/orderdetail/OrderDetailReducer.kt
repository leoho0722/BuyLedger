package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.observeLedger
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.reloadLedger

/**
 * 訂單詳情的邏輯：訂閱訂單的查詢，執行狀態變更與刪除
 *
 * @property orderId 詳情顯示的訂單編號
 * @property orders 全部訂單的查詢
 * @property effects 整理內容與寫入的副作用
 */
internal class OrderDetailReducer(
    private val orderId: String,
    private val orders: LedgerQuerySource<List<LedgerOrder>>,
    private val effects: OrderDetailEffects,
) : Reducer<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {

    /**
     * 還沒有讀到訂單的狀態
     *
     * @return 載入中
     */
    override fun initialState(): OrderDetailState = OrderDetailState(
        content = OrderDetailContent.Loading,
        isSaving = false,
        isConfirmingDeletion = false,
        notice = null,
        isClosing = false,
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(
        state: OrderDetailState,
        intent: OrderDetailIntent,
    ): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> = when (intent) {
        Started -> Next(state, effects = listOf(observeOrders()))

        is OrdersReceived -> receiveOrders(state, intent.orders)

        is DetailBuilt -> Next(state.copy(content = OrderDetailContent.Loaded(intent.detail)))

        OrdersLoadFailed -> Next(
            if (state.content is OrderDetailContent.Loaded) state else state.copy(content = OrderDetailContent.Failed),
        )

        OrderDetailIntent.RetryRequested -> Next(
            // 按下重試之前可能已經讀到新的內容，這時保留它
            if (state.content is OrderDetailContent.Loaded) state else state.copy(content = OrderDetailContent.Loading),
            effects = listOf(
                reloadLedger<OrderDetailIntent>(OrderDetailEffectKey.RELOAD_ORDERS, listOf(orders), OrdersLoadFailed),
            ),
        )

        OrderMissingConfirmed -> close(state)

        is OrderDetailIntent.StatusSelected -> selectStatus(state, intent.status)

        is StatusUpdated -> showSaved(state.copy(isSaving = false), intent.detail)

        is StatusConflicted -> showSaved(
            state.copy(isSaving = false, notice = OrderDetailNotice.CHANGED_ELSEWHERE),
            intent.detail,
        )

        StatusTargetMissing -> reportRemoved(state.copy(isSaving = false))

        StatusUpdateFailed -> Next(
            state.copy(isSaving = false, notice = OrderDetailNotice.STATUS_UPDATE_FAILED),
        )

        OrderDetailIntent.DeleteTapped -> Next(
            if (acceptsWrite(state)) state.copy(isConfirmingDeletion = true) else state,
        )

        OrderDetailIntent.DeletionDismissed -> Next(state.copy(isConfirmingDeletion = false))

        OrderDetailIntent.DeletionConfirmed -> confirmDeletion(state)

        OrderDeleted -> close(state.copy(isSaving = false))

        DeletionFailed -> Next(state.copy(isSaving = false, notice = OrderDetailNotice.DELETE_FAILED))

        OrderDetailIntent.EditTapped -> edit(state)

        OrderDetailIntent.MergeTapped -> merge(state)

        OrderDetailIntent.NoticeDismissed -> Next(state.copy(notice = null))
    }

    /**
     * 訂閱訂單
     *
     * @return 訂閱的副作用
     */
    private fun observeOrders(): Effect<OrderDetailIntent> = observeLedger<List<LedgerOrder>, OrderDetailIntent>(
        key = OrderDetailEffectKey.OBSERVE_ORDERS,
        source = orders,
        loadFailed = OrdersLoadFailed,
        received = ::OrdersReceived,
    )

    /**
     * 由讀到的清單找出這筆訂單；沒有時先確認
     *
     * @param state 目前的狀態
     * @param snapshot 讀到的全部訂單
     * @return 處理結果
     */
    private fun receiveOrders(
        state: OrderDetailState,
        snapshot: List<LedgerOrder>,
    ): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
        if (state.isClosing) return Next(state)
        val order = snapshot.firstOrNull { it.id == orderId }
        return if (order == null) {
            Next(
                state,
                effects = listOf(Effect.Cancel(OrderDetailEffectKey.BUILD_DETAIL), effects.confirmMissing()),
            )
        } else {
            Next(
                state,
                effects = listOf(Effect.Cancel(OrderDetailEffectKey.CONFIRM_MISSING), effects.buildDetail(order)),
            )
        }
    }

    /**
     * 先顯示寫入回傳的內容；正在整理的內容可能比它新，不取消
     *
     * @param state 目前的狀態
     * @param detail 寫入回傳的顯示內容
     * @return 處理結果
     */
    private fun showSaved(
        state: OrderDetailState,
        detail: OrderDetailData,
    ): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> =
        Next(state.copy(content = OrderDetailContent.Loaded(detail)))

    /**
     * 判斷能否開始一個寫入
     *
     * @param state 目前的狀態
     * @return 已經讀到訂單、沒有寫入中、也還沒要求關閉
     */
    private fun acceptsWrite(state: OrderDetailState): Boolean =
        state.content is OrderDetailContent.Loaded && !state.isSaving && !state.isClosing

    /**
     * 變更狀態；選到已合併時拒絕，選到目前的狀態時沒有作用
     *
     * @param state 目前的狀態
     * @param status 選取的狀態
     * @return 處理結果
     */
    private fun selectStatus(
        state: OrderDetailState,
        status: OrderStatus,
    ): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
        val detail = (state.content as? OrderDetailContent.Loaded)?.detail ?: return Next(state)
        if (state.isClosing) return Next(state)
        if (status == OrderStatus.MERGED) {
            return Next(state.copy(notice = OrderDetailNotice.MERGED_STATUS_REJECTED))
        }
        if (state.isSaving || status == detail.status) return Next(state)
        return Next(
            state.copy(isSaving = true, notice = null),
            effects = listOf(effects.updateStatus(seenStatus = detail.status, status = status)),
        )
    }

    /**
     * 使用者確認後刪除
     *
     * @param state 目前的狀態
     * @return 處理結果
     */
    private fun confirmDeletion(
        state: OrderDetailState,
    ): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
        if (!state.isConfirmingDeletion || !acceptsWrite(state)) return Next(state)
        return Next(
            state.copy(isConfirmingDeletion = false, isSaving = true, notice = null),
            effects = listOf(effects.deleteOrder()),
        )
    }

    /**
     * 要求關閉詳情，只送出一次
     *
     * @param state 目前的狀態
     * @return 處理結果
     */
    private fun close(state: OrderDetailState): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
        if (state.isClosing) return Next(state)
        return Next(
            state.copy(isClosing = true, isConfirmingDeletion = false),
            outputs = listOf(OrderDetailOutput.CloseRequested),
        )
    }

    /**
     * 狀態變更時訂單已經刪除：告知使用者並關閉
     *
     * @param state 目前的狀態
     * @return 處理結果
     */
    private fun reportRemoved(state: OrderDetailState): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
        val notice = OrderDetailNotice.REMOVED_ELSEWHERE
        val closing = close(state.copy(notice = notice))
        return Next(closing.state, outputs = listOf(OrderDetailOutput.NoticeRaised(notice)) + closing.outputs)
    }

    /**
     * 要求開啟編輯表單
     *
     * @param state 目前的狀態
     * @return 處理結果
     */
    private fun edit(state: OrderDetailState): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
        if (state.content !is OrderDetailContent.Loaded || state.isClosing) return Next(state)
        val destination = Destination.OrderForm(OrderEditSeed.Existing(orderId))
        return Next(state, outputs = listOf(OrderDetailOutput.Navigate(destination)))
    }

    /**
     * 要求開啟合併畫面；不能合併的訂單沒有作用
     *
     * @param state 目前的狀態
     * @return 處理結果
     */
    private fun merge(state: OrderDetailState): Next<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
        val detail = (state.content as? OrderDetailContent.Loaded)?.detail
        if (detail?.canMerge != true || state.isClosing) return Next(state)
        val destination = Destination.OrderMerge(orderId)
        return Next(state, outputs = listOf(OrderDetailOutput.Navigate(destination)))
    }
}
