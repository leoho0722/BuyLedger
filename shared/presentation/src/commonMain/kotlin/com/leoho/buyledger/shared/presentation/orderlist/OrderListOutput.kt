package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.presentation.Destination

/** 訂單清單交給父層的輸出 */
public sealed interface OrderListOutput {

    /**
     * 開啟訂單表單、合併畫面或設定頁
     *
     * @property destination 要開啟的畫面
     */
    public data class Navigate(val destination: Destination) : OrderListOutput

    /**
     * 開啟 AI 摘要
     *
     * @property prompt 給模型的內容
     * @property providerId 供應商代碼
     * @property chosenModel 使用者選擇的模型；`null` 代表跟隨預設
     */
    public data class AiSummaryRequested(
        val prompt: String,
        val providerId: String,
        val chosenModel: String?,
    ) : OrderListOutput

    /**
     * 使用者或導覽改了搜尋或篩選條件；正在看的訂單沒有列出時，父層收合它的詳情
     *
     * 列還沒跟上帳本時，等整理好才送出，見 [OrderListState.isFilterResultPending]
     */
    public data object FiltersChanged : OrderListOutput

    /**
     * 日期脈絡更新後，日期區間多排除了一些原本符合的訂單；父層只收合這些訂單的詳情
     *
     * @property orderIds 這次才被排除的訂單編號
     */
    public data class OrdersExcludedByDatePeriod(val orderIds: List<String>) : OrderListOutput

    /**
     * 訂單已經不存在，父層關閉它的詳情與編輯表單
     *
     * @property orderId 訂單編號
     */
    public data class OrderRemoved(val orderId: String) : OrderListOutput
}
