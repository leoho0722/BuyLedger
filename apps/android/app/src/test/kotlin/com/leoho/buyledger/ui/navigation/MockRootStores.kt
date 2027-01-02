package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.campaigns.CampaignGrouping
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.shared.presentation.dashboard.DashboardContent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardIntent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardOutput
import com.leoho.buyledger.shared.presentation.dashboard.DashboardState
import com.leoho.buyledger.shared.presentation.insights.InsightsContent
import com.leoho.buyledger.shared.presentation.insights.InsightsIntent
import com.leoho.buyledger.shared.presentation.insights.InsightsOutput
import com.leoho.buyledger.shared.presentation.insights.InsightsRange
import com.leoho.buyledger.shared.presentation.insights.InsightsState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDeleteConfirmation
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterOptions
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterSheet
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListLoadState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListRow
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState

/**
 * 一個分頁被告知顯示或離開畫面
 *
 * @property tab 分頁
 * @property isVisible 是否在畫面上
 */
internal data class TabVisibility(val tab: AppTab, val isVisible: Boolean)

/**
 * 代替四個根畫面的 Store，並記錄建立了幾個
 *
 * @param orders 訂單清單一開始的狀態
 */
internal class MockRootStores(orders: OrderListState = orderListState()) {

    /** 四個 Store 收到的顯示與離開，依收到的順序 */
    val visibilityChanges = mutableListOf<TabVisibility>()

    /** 總覽 */
    val dashboard = MockStore<DashboardState, DashboardIntent, DashboardOutput>(
        initialState = DashboardState(DashboardContent.Loading, activeOrderCount = 0),
        trigger = DashboardIntent.ScreenAppeared,
        onReceive = { if (it is DashboardIntent.TabVisibilityChanged) record(AppTab.DASHBOARD, it.isVisible) },
    )

    /** 訂單清單 */
    val orderList = MockStore<OrderListState, OrderListIntent, OrderListOutput>(
        initialState = orders,
        trigger = OrderListIntent.ScreenAppeared,
        onReceive = { if (it is OrderListIntent.TabVisibilityChanged) record(AppTab.ORDERS, it.isVisible) },
    )

    /** 開團清單 */
    val campaignList = MockStore<CampaignListState, CampaignListIntent, CampaignListOutput>(
        initialState = CampaignListState(
            content = CampaignListContent.Loading,
            statusFilter = null,
            grouping = CampaignGrouping.DAY,
            deletionCandidate = null,
            notice = null,
            reminderFeedback = null,
        ),
        trigger = CampaignListIntent.ScreenAppeared,
        onReceive = { if (it is CampaignListIntent.TabVisibilityChanged) record(AppTab.CAMPAIGNS, it.isVisible) },
    )

    /** 分析 */
    val insights = MockStore<InsightsState, InsightsIntent, InsightsOutput>(
        initialState = InsightsState(InsightsRange.THIRTY_DAYS, InsightsContent.Loading),
        trigger = InsightsIntent.ScreenAppeared,
        onReceive = { if (it is InsightsIntent.TabVisibilityChanged) record(AppTab.INSIGHTS, it.isVisible) },
    )

    /** 訂單清單收到的篩選要求，不含顯示與離開 */
    val orderListRequests: List<OrderListIntent>
        get() = orderList.received.filterNot { it is OrderListIntent.TabVisibilityChanged }

    /** 受測對象要求建立的次數，四個 Store 合計 */
    var createdCount = 0
        private set

    /** 每個 Store 是否已經關閉，依總覽、訂單、開團、分析的順序 */
    val closedStates: List<Boolean>
        get() = listOf(dashboard.isClosed, orderList.isClosed, campaignList.isClosed, insights.isClosed)

    /** 交給受測對象，每次都給同一組 Store */
    val factories = RootStoreFactories(
        dashboard = { count(dashboard.store) },
        orderList = { count(orderList.store) },
        campaignList = { count(campaignList.store) },
        insights = { count(insights.store) },
    )

    /**
     * 記錄一次顯示或離開
     *
     * @param tab 收到的分頁
     * @param isVisible 是否在畫面上
     */
    private fun record(tab: AppTab, isVisible: Boolean) {
        visibilityChanges += TabVisibility(tab, isVisible)
    }

    /**
     * 記錄一次建立
     *
     * @param T Store 的型別
     * @param store 要交給受測對象的 Store
     * @return 同一個 Store
     */
    private fun <T> count(store: T): T = store.also { createdCount += 1 }
}

/**
 * 組出訂單清單的狀態，沒有指定的條件都是沒有篩選
 *
 * @param listedOrders 列出的訂單編號
 * @param loadState 讀取訂單的進度
 * @param filterSheet 開著的篩選面板；沒有開時為 `null`
 * @param deleteConfirmation 正在確認刪除的訂單；沒有時為 `null`
 * @param isFilterResultPending 列是否還沒跟上帳本
 * @return 清單的狀態
 */
internal fun orderListState(
    listedOrders: List<String> = emptyList(),
    loadState: OrderListLoadState = OrderListLoadState.LOADED,
    filterSheet: OrderListFilterSheet? = null,
    deleteConfirmation: OrderListDeleteConfirmation? = null,
    isFilterResultPending: Boolean = false,
): OrderListState = OrderListState(
    searchText = "",
    statusFilter = null,
    datePeriod = OrderListDatePeriod.ALL,
    selectedCategories = emptySet(),
    selectedPaymentMethod = null,
    loadState = loadState,
    rows = listedOrders.map(::orderListRow),
    sections = emptyList(),
    timeZoneId = "Asia/Taipei",
    options = OrderListFilterOptions(),
    isSelecting = false,
    selectedOrderIds = emptySet(),
    isAllSelected = false,
    filterSheet = filterSheet,
    categoryPicker = null,
    deleteConfirmation = deleteConfirmation,
    notice = null,
    isAISummaryDisabledAlertShown = false,
    isFilterResultPending = isFilterResultPending,
)

/**
 * 組出訂單清單的一列，導覽只使用編號
 *
 * @param id 訂單編號
 * @return 其他內容固定的一列
 */
private fun orderListRow(id: String): OrderListRow = OrderListRow(
    id = id,
    customerName = "王小明",
    status = OrderStatus.CONFIRMED,
    orderedAtEpochMillis = 0,
    itemSummary = null,
    categories = emptyList(),
    revenue = "0",
    profit = "0",
    canMerge = true,
)
