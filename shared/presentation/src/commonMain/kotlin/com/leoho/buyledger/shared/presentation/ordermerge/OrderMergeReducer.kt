package com.leoho.buyledger.shared.presentation.ordermerge

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.domain.MAX_ORDER_PHOTO_COUNT
import com.leoho.buyledger.shared.domain.canMerge
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.observeLedger
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.reloadLedger

/**
 * 合併訂單畫面的邏輯：列出可以併入主訂單的訂單，挑選要保留的照片
 *
 * 不計算也不寫入合併結果；確認表單依送出的編號與照片重新讀取，使用者儲存時才寫入
 *
 * @property primaryId 主訂單編號
 * @property orders 全部訂單的查詢
 * @property effects 讀取訂單與建立候選列的副作用
 */
internal class OrderMergeReducer(
    private val primaryId: String,
    private val orders: LedgerQuerySource<List<LedgerOrder>>,
    private val effects: OrderMergeEffects,
) : Reducer<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {

    /**
     * 還沒有讀到訂單的狀態
     *
     * @return 載入中的候選步驟
     */
    override fun initialState(): OrderMergeState = OrderMergeState(
        content = OrderMergeContent.Loading,
        searchText = "",
        step = OrderMergeStep.SelectCandidate,
        loadingCandidateId = null,
        notice = null,
        isFinished = false,
        board = null,
        pendingSecondaryId = null,
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(
        state: OrderMergeState,
        intent: OrderMergeIntent,
    ): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> = when (intent) {
        Started -> Next(state, effects = listOf(observeOrders()))
        is OrdersReceived -> receiveOrders(state, intent.orders)
        is CandidatesBuilt -> Next(
            state.copy(
                board = intent.board,
                content = OrderMergeContent.Loaded(intent.board.sections(state.searchText)),
            ),
        )
        OrdersLoadFailed -> Next(
            if (state.content is OrderMergeContent.Loaded) state else state.copy(content = OrderMergeContent.Failed),
        )
        OrderMergeIntent.RetryRequested -> Next(
            // 按下重試之前可能已經讀到新的內容，這時保留它
            if (state.content is OrderMergeContent.Loaded) {
                state
            } else {
                state.copy(content = OrderMergeContent.Loading, board = null)
            },
            effects = listOf(
                reloadLedger<OrderMergeIntent>(OrderMergeEffectKey.RELOAD_ORDERS, listOf(orders), OrdersLoadFailed),
            ),
        )
        is OrderMergeIntent.SearchTextChanged -> Next(search(state, intent.text))
        is OrderMergeIntent.CandidateTapped -> tapCandidate(state, intent.orderId)
        is OrderMergeIntent.PhotoToggled -> togglePhoto(state, intent.index)
        OrderMergeIntent.PhotoSelectionConfirmed -> confirmPhotos(state)
        OrderMergeIntent.BackToCandidatesTapped -> returnToCandidates(state)
        OrderMergeIntent.CancelTapped -> close(state)
        OrderMergeIntent.NoticeDismissed -> Next(state.copy(notice = null))
        is SourcesLoaded -> receiveSources(state, intent.sources)
        SourcesLoadFailed -> Next(state.copy(loadingCandidateId = null, notice = OrderMergeNotice.LOAD_FAILED))
        SourcesChanged -> Next(state.copy(loadingCandidateId = null, notice = OrderMergeNotice.SOURCES_CHANGED))
    }

    /**
     * 訂閱訂單
     *
     * @return 訂閱的副作用
     */
    private fun observeOrders(): Effect<OrderMergeIntent> = observeLedger<List<LedgerOrder>, OrderMergeIntent>(
        key = OrderMergeEffectKey.OBSERVE_ORDERS,
        source = orders,
        loadFailed = OrdersLoadFailed,
        received = ::OrdersReceived,
    )

    /**
     * 以新的訂單重建候選列；主訂單已經不在或不能合併時要求關閉
     *
     * @param state 目前的狀態
     * @param snapshot 讀到的全部訂單
     * @return 處理結果
     */
    private fun receiveOrders(
        state: OrderMergeState,
        snapshot: List<LedgerOrder>,
    ): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {
        if (state.isFinished) return Next(state)
        val primary = snapshot.firstOrNull { it.id == primaryId }
        if (primary == null || !primary.status.canMerge()) return close(state)
        return Next(
            state,
            effects = listOf(effects.buildCandidates(primary, snapshot, state.board?.calendarSettings)),
        )
    }

    /**
     * 套用搜尋文字
     *
     * @param state 目前的狀態
     * @param text 搜尋框的文字
     * @return 新的狀態
     */
    private fun search(state: OrderMergeState, text: String): OrderMergeState {
        val content = state.board?.let { OrderMergeContent.Loaded(it.sections(text)) } ?: state.content
        return state.copy(searchText = text, content = content)
    }

    /**
     * 讀取點選的候選訂單
     *
     * @param state 目前的狀態
     * @param orderId 點選的訂單編號
     * @return 處理結果
     */
    private fun tapCandidate(
        state: OrderMergeState,
        orderId: String,
    ): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {
        val isCandidate = state.board?.rows?.any { it.candidate.id == orderId } == true
        if (state.isFinished || state.step != OrderMergeStep.SelectCandidate || !isCandidate) return Next(state)
        return Next(
            state.copy(loadingCandidateId = orderId, notice = null),
            effects = listOf(effects.loadSources(primaryId, orderId)),
        )
    }

    /**
     * 照片沒有超過上限時保留全部並完成；超過時進入挑選步驟，預先勾選排在前面的照片
     *
     * @param state 目前的狀態
     * @param sources 副訂單的編號與兩筆訂單的照片
     * @return 處理結果
     */
    private fun receiveSources(
        state: OrderMergeState,
        sources: OrderMergeSources,
    ): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {
        if (sources.photos.size <= MAX_ORDER_PHOTO_COUNT) {
            return complete(state, sources.secondaryId, sources.photos.map { it.photo.sha256 })
        }
        val photos = sources.photos.mapIndexed { index, source ->
            OrderMergePhoto(
                orderId = source.orderId,
                sha256 = source.photo.sha256,
                byteCount = source.photo.byteCount,
                isSelected = index < MAX_ORDER_PHOTO_COUNT,
            )
        }
        return Next(
            state.copy(
                step = OrderMergeStep.SelectPhotos(photos, MAX_ORDER_PHOTO_COUNT),
                loadingCandidateId = null,
                pendingSecondaryId = sources.secondaryId,
            ),
        )
    }

    /**
     * 切換一張照片；已經勾滿時不再新增
     *
     * @param state 目前的狀態
     * @param index 照片的位置
     * @return 處理結果
     */
    private fun togglePhoto(
        state: OrderMergeState,
        index: Int,
    ): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {
        val step = state.step as? OrderMergeStep.SelectPhotos ?: return Next(state)
        if (state.isFinished || index !in step.photos.indices) return Next(state)
        val photo = step.photos[index]
        if (!photo.isSelected && step.selectedCount >= step.maximumCount) return Next(state)
        val photos = step.photos.toMutableList()
        photos[index] = photo.copy(isSelected = !photo.isSelected)
        return Next(state.copy(step = step.copy(photos = photos)))
    }

    /**
     * 以目前勾選的照片完成挑選
     *
     * @param state 目前的狀態
     * @return 處理結果
     */
    private fun confirmPhotos(state: OrderMergeState): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {
        val step = state.step as? OrderMergeStep.SelectPhotos ?: return Next(state)
        val secondaryId = state.pendingSecondaryId
        if (state.isFinished || secondaryId == null) return Next(state)
        return complete(state, secondaryId, step.photos.filter { it.isSelected }.map { it.sha256 })
    }

    /**
     * 結束合併畫面，交出開啟確認表單的方式
     *
     * @param state 目前的狀態
     * @param secondaryId 副訂單編號
     * @param keptPhotoHashes 要保留的照片，依顯示的順序
     * @return 處理結果
     */
    private fun complete(
        state: OrderMergeState,
        secondaryId: String,
        keptPhotoHashes: List<String>,
    ): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> = Next(
        state.copy(isFinished = true, loadingCandidateId = null),
        outputs = listOf(OrderMergeOutput.Completed(OrderEditSeed.Merge(primaryId, secondaryId, keptPhotoHashes))),
    )

    /**
     * 回到候選清單，丟棄挑選中的照片
     *
     * @param state 目前的狀態
     * @return 處理結果
     */
    private fun returnToCandidates(state: OrderMergeState): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {
        if (state.isFinished || state.step !is OrderMergeStep.SelectPhotos) return Next(state)
        return Next(state.copy(step = OrderMergeStep.SelectCandidate, pendingSecondaryId = null))
    }

    /**
     * 結束合併並要求關閉，只送出一次
     *
     * @param state 目前的狀態
     * @return 處理結果
     */
    private fun close(state: OrderMergeState): Next<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {
        if (state.isFinished) return Next(state)
        return Next(
            state.copy(isFinished = true, loadingCandidateId = null),
            effects = listOf(
                Effect.Cancel(OrderMergeEffectKey.BUILD_CANDIDATES),
                Effect.Cancel(OrderMergeEffectKey.LOAD_SOURCES),
            ),
            outputs = listOf(OrderMergeOutput.CloseRequested),
        )
    }
}
