package com.leoho.buyledger.shared.presentation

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

    /** 開團清單 */
    public data object AllCampaigns : Destination

    /** 新增一筆訂單的表單 */
    public data object NewOrder : Destination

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
