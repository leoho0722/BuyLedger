package com.leoho.buyledger.shared.presentation.orderedit

/**
 * 開啟訂單表單的方式
 *
 * 只帶編號與照片雜湊，不帶訂單內容：表單開啟時一律讀最新的內容，不會以畫面上過期的資料當基底
 */
public sealed interface OrderEditSeed {

    /**
     * 新增訂單
     *
     * @property campaignName 預先選好的開團名稱，沒有時為 `null`
     */
    public data class New(val campaignName: String?) : OrderEditSeed

    /**
     * 編輯現有的訂單
     *
     * @property orderId 訂單編號
     */
    public data class Existing(val orderId: String) : OrderEditSeed

    /**
     * 確認兩筆訂單合併後的內容
     *
     * @property primaryId 主訂單編號
     * @property secondaryId 副訂單編號
     * @property keptPhotoHashes 要保留的照片雜湊，依合併後的順序
     */
    public data class Merge(
        val primaryId: String,
        val secondaryId: String,
        val keptPhotoHashes: List<String>,
    ) : OrderEditSeed

    /**
     * 由序列化的草稿還原行程終止前的表單；iOS 不使用
     *
     * 草稿產生時正在儲存或已經存好，而且訂單已經寫入時，不開啟表單，直接送出原本儲存成功的輸出；沒有寫入時是可以再次儲存的表單
     *
     * @property draft 草稿帶著使用者的輸入與基底，基底過期與否在存檔時才判斷
     */
    public data class Restored(val draft: OrderDraft) : OrderEditSeed
}
