package com.leoho.buyledger.shared.presentation

import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed

/** 開啟另一個畫面的目的地，兩個平台解讀同一份 */
public sealed interface Destination {

    /**
     * 只列出一位客戶訂單的訂單清單
     *
     * @property customerName 客戶名稱
     */
    public data class OrdersOfCustomer(val customerName: String) : Destination

    /** 資料遷移狀態頁，只有顯示這個入口的平台會送出 */
    public data object MigrationStatus : Destination

    /** 設定頁 */
    public data object Settings : Destination

    /** 開團清單 */
    public data object AllCampaigns : Destination

    /**
     * 一筆訂單的詳情
     *
     * @property orderId 訂單編號
     */
    public data class OrderDetail(val orderId: String) : Destination

    /**
     * 新增、編輯訂單的表單，包含確認合併後的內容
     *
     * @property seed 開啟表單的方式
     */
    public data class OrderForm(val seed: OrderEditSeed) : Destination

    /**
     * 選擇要和這筆訂單合併的另一筆
     *
     * @property primaryId 主訂單編號
     */
    public data class OrderMerge(val primaryId: String) : Destination

    /** 訂單清單，保留使用者原本的篩選條件 */
    public data object AllOrders : Destination

    /**
     * 只列出一個類別訂單的訂單清單
     *
     * @property categoryName 類別名稱
     */
    public data class OrdersOfCategory(val categoryName: String) : Destination

    /**
     * 一個開團的詳情
     *
     * @property campaignId 開團的識別碼
     */
    public data class CampaignDetail(val campaignId: String) : Destination

    /**
     * 開團的新增或編輯表單
     *
     * @property campaignId 要編輯的開團識別碼；新增時為 `null`
     */
    public data class CampaignForm(val campaignId: String?) : Destination
}
