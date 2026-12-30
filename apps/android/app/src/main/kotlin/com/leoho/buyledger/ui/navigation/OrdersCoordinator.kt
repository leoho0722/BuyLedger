package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryOutput
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailNotice
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListLoadState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeOutput

/**
 * 訂單分頁的導覽，清單之上最多一個詳情，再上面最多一個表單、合併或 AI 摘要
 *
 * @property backStack 這個分頁的返回堆疊
 * @property list 取得常駐的清單 Store；資料還不能使用時為 `null`，這時不開啟任何畫面
 * @property isTabSelected 訂單分頁是不是目前的分頁
 * @property navigate 開啟其他分頁也會用到的目的地
 */
class OrdersCoordinator(
    private val backStack: TabBackStack<AppScreenKey>,
    private val list: () -> StoreHandle<OrderListState, OrderListIntent, OrderListOutput>?,
    private val isTabSelected: () -> Boolean,
    private val navigate: (Destination) -> Unit,
) {

    /** 開著的詳情；沒有時為 `null` */
    private val detailEntry: BackStackEntry<AppScreenKey>?
        get() = backStack.entries.lastOrNull { it.key is AppScreenKey.OrderDetail }

    /** 開著的詳情顯示的訂單編號；沒有時為 `null` */
    val openDetailId: String?
        get() = detailEntry?.key?.detailOrderId

    /** 是否開著表單、合併或 AI 摘要；這時清單與詳情的確認框與通知要等它關閉 */
    val isPresentingItem: Boolean
        get() = backStack.isPresentingItem

    /** 詳情自行關閉的原因，由清單告知使用者；沒有時為 `null` */
    var closedDetailNotice: OrderDetailNotice? by mutableStateOf(null)
        private set

    /** 清單還在讀取，讀到訂單之後要再確認詳情的訂單有沒有列出 */
    private var isCollapsePending = false

    /** 開啟過的 AI 摘要數量，也是最近一次的編號 */
    private var lastAiSummaryId = 0L

    /** 最近一次開啟 AI 摘要的內容；關閉之後為 `null` */
    private var aiSummaryRequest: AiSummaryOpenRequest? = null

    /**
     * 改變清單的篩選條件；詳情的訂單不在新的結果裡時收起詳情
     *
     * @param intent 指定客戶或類別的意圖
     */
    fun showOrders(intent: OrderListIntent) {
        val store = list() ?: return
        store.send(intent)
        collapseExcludedDetail()
    }

    /**
     * 開啟一筆訂單的詳情，取代目前的詳情；已經開著同一筆時保留。表單或 sheet 開著時不做事
     *
     * @param orderId 訂單編號
     */
    fun openDetail(orderId: String) {
        if (list() == null || backStack.isPresentingItem) return
        // 使用者直接選了這筆，不再受先前的篩選影響
        isCollapsePending = false
        backStack.showAboveRoot(AppScreenKey.OrderDetail(orderId))
    }

    /**
     * 在目前的畫面上開啟表單、合併或 AI 摘要；已經開著一個，或清單的篩選面板開著時不做事
     *
     * @param key 要顯示的畫面
     */
    fun present(key: AppScreenKey) {
        val state = list()?.state?.value ?: return
        if (state.canPresent()) backStack.push(key)
    }

    /**
     * 處理訂單清單的輸出
     *
     * @param output 清單的 Store 送出的輸出
     */
    fun handleList(output: OrderListOutput) {
        when (output) {
            is OrderListOutput.Navigate -> navigate(output.destination)

            is OrderListOutput.AiSummaryRequested ->
                presentAiSummary(AiSummaryOpenRequest(output.prompt, output.providerId, output.chosenModel))

            OrderListOutput.FiltersChanged -> collapseExcludedDetail()

            is OrderListOutput.OrdersExcludedByDatePeriod -> if (openDetailId in output.orderIds) closeDetail()

            is OrderListOutput.OrderRemoved -> backStack.removeAll { it.key.isShowing(output.orderId) }
        }
    }

    /**
     * 處理訂單詳情的輸出
     *
     * @param entryId 送出輸出的那一層
     * @param output 詳情的 Store 送出的輸出
     */
    fun handleDetail(entryId: Long, output: OrderDetailOutput) {
        when (output) {
            is OrderDetailOutput.Navigate -> navigate(output.destination)

            OrderDetailOutput.CloseRequested -> backStack.remove(entryId)

            // 前一則還沒看過時不換掉它
            is OrderDetailOutput.NoticeRaised -> closedDetailNotice = closedDetailNotice ?: output.notice
        }
    }

    /**
     * 處理訂單表單的輸出
     *
     * @param entryId 送出輸出的那一層
     * @param output 表單的 Store 送出的輸出
     */
    fun handleEdit(entryId: Long, output: OrderEditOutput) {
        when (output) {
            OrderEditOutput.CloseRequested,
            is OrderEditOutput.OrderCreated,
            is OrderEditOutput.OrderUpdated,
            -> backStack.remove(entryId)

            is OrderEditOutput.OrdersMerged -> {
                val removedIds = output.sourceIds - output.orderId
                backStack.removeAll { it.id == entryId || it.key.detailOrderId in removedIds }
            }
        }
    }

    /**
     * 處理合併流程的輸出
     *
     * @param entryId 送出輸出的那一層
     * @param output 合併的 Store 送出的輸出
     */
    fun handleMerge(entryId: Long, output: OrderMergeOutput) {
        when (output) {
            is OrderMergeOutput.SourcesSelected ->
                if (isTabSelected() && backStack.entries.last().id == entryId) {
                    backStack.replaceTop(AppScreenKey.OrderForm(output.seed.toMergeOpening()))
                } else {
                    // 使用者已經離開合併流程，不再開啟確認表單
                    backStack.remove(entryId)
                }

            OrderMergeOutput.CloseRequested -> backStack.remove(entryId)
        }
    }

    /**
     * 處理 AI 摘要的輸出
     *
     * @param entryId 送出輸出的那一層
     * @param output AI 摘要的 Store 送出的輸出
     */
    fun handleAiSummary(entryId: Long, output: AiSummaryOutput) {
        when (output) {
            AiSummaryOutput.CloseRequested -> {
                val closing = backStack.entries.find { it.id == entryId }?.key
                backStack.remove(entryId)
                if (closing == AppScreenKey.AiSummary(lastAiSummaryId)) aiSummaryRequest = null
            }
        }
    }

    /** 使用者看過詳情關閉的原因 */
    fun dismissClosedDetailNotice() {
        closedDetailNotice = null
    }

    /**
     * 取得開啟 AI 摘要的內容；關閉之後不再保留，畫面要在第一次顯示時記住
     *
     * @param requestId [AppScreenKey.AiSummary] 的編號
     * @return 要送給 AI 的內容；已經關閉或不是最近一次時為 `null`
     */
    fun aiSummaryRequest(requestId: Long): AiSummaryOpenRequest? =
        aiSummaryRequest.takeIf { requestId == lastAiSummaryId }

    /** 清單的狀態改變；之前在讀取期間要求的確認，讀完之後補做一次 */
    internal fun listStateChanged() {
        if (isCollapsePending) collapseExcludedDetail()
    }

    /** 資料不能再使用：回到清單，並清除只在記憶體的內容 */
    internal fun reset() {
        backStack.popToRoot()
        closedDetailNotice = null
        isCollapsePending = false
        aiSummaryRequest = null
    }

    /**
     * 開啟 AI 摘要；準備內容的期間離開了分頁，或又出現確認框或通知時不開啟
     *
     * @param request 要送給 AI 的內容
     */
    private fun presentAiSummary(request: AiSummaryOpenRequest) {
        val state = list()?.state?.value ?: return
        if (!isTabSelected()) return
        if (state.isShowingDialog || closedDetailNotice != null || !state.canPresent()) return
        lastAiSummaryId += 1
        aiSummaryRequest = request
        backStack.push(AppScreenKey.AiSummary(lastAiSummaryId))
    }

    /**
     * 詳情的訂單沒有列在清單裡時收起詳情；清單還在讀取時先記下來，讀完再確認
     *
     * 列還沒跟上帳本時不確認，清單整理好之後會再送出 [OrderListOutput.FiltersChanged]
     */
    private fun collapseExcludedDetail() {
        val state = list()?.state?.value ?: return
        isCollapsePending = state.loadState == OrderListLoadState.LOADING
        if (isCollapsePending || state.isFilterResultPending) return
        if (state.rows.none { it.id == openDetailId }) closeDetail()
    }

    /** 收起詳情，上面的表單保留；沒有詳情時不做事 */
    private fun closeDetail() {
        detailEntry?.let { backStack.remove(it.id) }
    }

    /**
     * 是否可以在返回堆疊上再開啟表單或 sheet
     *
     * @receiver 清單目前的狀態
     * @return 沒有開著其他表單、sheet 與清單自己的篩選面板時為 `true`
     */
    private fun OrderListState.canPresent(): Boolean =
        !backStack.isPresentingItem && filterSheet == null && categoryPicker == null
}

/** 清單是否正在顯示確認框或通知 */
private val OrderListState.isShowingDialog: Boolean
    get() = deleteConfirmation != null || notice != null || isAiSummaryDisabledAlertShown

/** 詳情顯示的訂單編號；不是訂單詳情時為 `null` */
private val AppScreenKey.detailOrderId: String?
    get() = (this as? AppScreenKey.OrderDetail)?.orderId

/**
 * 是不是這筆訂單的詳情或編輯表單
 *
 * @receiver 返回堆疊上的畫面
 * @param orderId 訂單編號
 * @return 訂單被刪除後要一起關閉時為 `true`
 */
private fun AppScreenKey.isShowing(orderId: String): Boolean =
    detailOrderId == orderId || this == AppScreenKey.OrderForm(OrderFormOpening.Existing(orderId))
