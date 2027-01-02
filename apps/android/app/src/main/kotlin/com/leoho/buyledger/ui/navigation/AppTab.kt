package com.leoho.buyledger.ui.navigation

import androidx.annotation.StringRes
import com.leoho.buyledger.R

/**
 * App 的分頁，順序就是顯示的順序；名稱會寫進系統保存的狀態
 *
 * @property root 分頁的第一個畫面
 * @property titleId 分頁名稱的字串資源
 */
enum class AppTab(val root: AppScreenKey, @param:StringRes val titleId: Int) {

    /** 總覽，App 從這裡開始 */
    DASHBOARD(AppScreenKey.Dashboard, R.string.dashboard_overview_title_overview),

    /** 訂單 */
    ORDERS(AppScreenKey.OrderList, R.string.orders_list_title),

    /** 開團 */
    CAMPAIGNS(AppScreenKey.CampaignList, R.string.orders_detail_title_campaigns),

    /** 分析 */
    INSIGHTS(AppScreenKey.Insights, R.string.orders_filter_title_insights),

    /** 更多：主檔、工具與設定 */
    MORE(AppScreenKey.More, R.string.common_action_label_more),
}
