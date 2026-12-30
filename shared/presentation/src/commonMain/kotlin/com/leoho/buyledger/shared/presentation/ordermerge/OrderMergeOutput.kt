package com.leoho.buyledger.shared.presentation.ordermerge

import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed

/** 合併訂單畫面交給父層的輸出 */
public sealed interface OrderMergeOutput {

    /**
     * 選好要合併的訂單與要保留的照片
     *
     * @property seed 開啟確認表單的方式；表單依它重新讀取兩筆訂單並算出合併內容
     */
    public data class SourcesSelected(val seed: OrderEditSeed.Merge) : OrderMergeOutput

    /** 關閉合併畫面，沒有任何訂單被改變 */
    public data object CloseRequested : OrderMergeOutput
}
