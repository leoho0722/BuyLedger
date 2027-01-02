package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.bridge.AndroidSharedEnvironment
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.shared.presentation.dashboard.DashboardIntent
import com.leoho.buyledger.shared.presentation.dashboard.DashboardOutput
import com.leoho.buyledger.shared.presentation.dashboard.DashboardState
import com.leoho.buyledger.shared.presentation.insights.InsightsIntent
import com.leoho.buyledger.shared.presentation.insights.InsightsOutput
import com.leoho.buyledger.shared.presentation.insights.InsightsState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch

/**
 * 建立四個根畫面的 Store
 *
 * @property dashboard 總覽
 * @property orderList 訂單清單
 * @property campaignList 開團清單
 * @property insights 分析
 */
class RootStoreFactories(
    val dashboard: () -> Store<DashboardState, DashboardIntent, DashboardOutput>,
    val orderList: () -> Store<OrderListState, OrderListIntent, OrderListOutput>,
    val campaignList: () -> Store<CampaignListState, CampaignListIntent, CampaignListOutput>,
    val insights: () -> Store<InsightsState, InsightsIntent, InsightsOutput>,
)

/**
 * 以共用模組建立四個根畫面的 Store
 *
 * @param environment 建立 Store 的共用物件
 * @return 每次都建立新的 Store
 */
fun makeRootStoreFactories(environment: AndroidSharedEnvironment): RootStoreFactories = RootStoreFactories(
    dashboard = environment::makeDashboardStore,
    orderList = environment::makeOrderListStore,
    campaignList = environment::makeCampaignListStore,
    insights = environment::makeInsightsStore,
)

/**
 * 四個根畫面的 Store，資料可以使用期間一直存在
 *
 * 根畫面被其他畫面蓋住或還沒顯示過時，其他分頁仍要讀它的狀態、送意圖給它
 *
 * @property dashboard 總覽
 * @property orderList 訂單清單
 * @property campaignList 開團清單
 * @property insights 分析
 */
class RootStores(
    val dashboard: StoreHandle<DashboardState, DashboardIntent, DashboardOutput>,
    val orderList: StoreHandle<OrderListState, OrderListIntent, OrderListOutput>,
    val campaignList: StoreHandle<CampaignListState, CampaignListIntent, CampaignListOutput>,
    val insights: StoreHandle<InsightsState, InsightsIntent, InsightsOutput>,
) {

    /** 全部的 Store */
    private val handles: List<StoreHandle<*, *, *>> = listOf(dashboard, orderList, campaignList, insights)

    /** 收取並處理四個 Store 的輸出；直到取消才返回 */
    suspend fun collectOutputs() {
        coroutineScope {
            handles.forEach { handle -> launch { handle.collectOutputs() } }
        }
    }

    /**
     * 告知一個分頁的 Store 它顯示或離開畫面；離開期間只收下新的內容，回到畫面時才以最新的內容計算一次
     *
     * @param tab 顯示或離開畫面的分頁；更多分頁的第一個畫面沒有 Store，不做事
     * @param isVisible 分頁是否在畫面上
     */
    fun changeVisibility(tab: AppTab, isVisible: Boolean) {
        when (tab) {
            AppTab.DASHBOARD -> dashboard.send(DashboardIntent.TabVisibilityChanged(isVisible))
            AppTab.ORDERS -> orderList.send(OrderListIntent.TabVisibilityChanged(isVisible))
            AppTab.CAMPAIGNS -> campaignList.send(CampaignListIntent.TabVisibilityChanged(isVisible))
            AppTab.INSIGHTS -> insights.send(InsightsIntent.TabVisibilityChanged(isVisible))
            AppTab.MORE -> Unit
        }
    }

    /** 關閉四個 Store，並處理還沒取走的輸出 */
    fun close() {
        handles.forEach { it.close() }
    }
}
