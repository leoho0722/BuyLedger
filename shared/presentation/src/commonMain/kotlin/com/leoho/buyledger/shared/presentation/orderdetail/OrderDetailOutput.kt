package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.presentation.Destination

/** 訂單詳情交給父層的輸出 */
public sealed interface OrderDetailOutput {

    /**
     * 開啟另一個畫面
     *
     * @property destination 要開啟的畫面
     */
    public data class Navigate(val destination: Destination) : OrderDetailOutput

    /** 這筆訂單已經不在，關閉詳情；只送出一次 */
    public data object CloseRequested : OrderDetailOutput

    /**
     * 詳情即將關閉，說明要在關閉後顯示
     *
     * @property notice 要顯示的說明
     */
    public data class NoticeRaised(val notice: OrderDetailNotice) : OrderDetailOutput
}
