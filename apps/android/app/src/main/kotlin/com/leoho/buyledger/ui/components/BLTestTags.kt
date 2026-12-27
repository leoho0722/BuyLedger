package com.leoho.buyledger.ui.components

/** UI 測試用來找元素的標記；只用在文字可能相同的列，其他元素以文字或說明找 */
object BLTestTags {

    /**
     * 清單裡的一筆訂單，同一位客戶可能有多筆
     *
     * @param orderId 訂單編號
     * @return 例如 `order.BL-2604-018`
     */
    fun order(orderId: String): String = "order.$orderId"

    /**
     * 清單裡的一個開團
     *
     * @param campaignId 開團的識別碼
     * @return 例如 `campaign.東京五月團`
     */
    fun campaign(campaignId: String): String = "campaign.$campaignId"

    /**
     * 篩選的一個選項，名稱可能和清單的內容相同
     *
     * @param option 選項的名稱
     * @return 例如 `filter.已到貨`
     */
    fun filterOption(option: String): String = "filter.$option"
}
