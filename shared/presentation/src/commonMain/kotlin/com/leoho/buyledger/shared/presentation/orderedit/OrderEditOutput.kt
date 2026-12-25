package com.leoho.buyledger.shared.presentation.orderedit

/** 訂單表單交給宿主的輸出 */
public sealed interface OrderEditOutput {

    /** 沒有儲存任何內容，要求關閉表單 */
    public data object Closed : OrderEditOutput

    /**
     * 新增了一筆訂單，要求關閉表單
     *
     * @property orderId 新訂單的編號
     */
    public data class OrderCreated(val orderId: String) : OrderEditOutput

    /**
     * 更新了一筆訂單，要求關閉表單
     *
     * @property orderId 訂單編號
     */
    public data class OrderUpdated(val orderId: String) : OrderEditOutput

    /**
     * 儲存了合併後的訂單，要求關閉表單；指向來源訂單的詳情由收到的一方關閉
     *
     * @property orderId 新訂單的編號
     * @property sourceIds 兩筆來源的編號，主訂單在前
     */
    public data class OrdersMerged(val orderId: String, val sourceIds: List<String>) : OrderEditOutput

    /**
     * 這些暫存照片不會再用到，由平台刪除
     *
     * @property paths 暫存檔路徑
     */
    public data class StagedPhotosDiscarded(val paths: List<String>) : OrderEditOutput
}
