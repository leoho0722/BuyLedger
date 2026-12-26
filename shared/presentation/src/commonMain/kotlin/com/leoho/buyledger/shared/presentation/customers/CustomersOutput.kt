package com.leoho.buyledger.shared.presentation.customers

import com.leoho.buyledger.shared.presentation.Destination

/** 客戶頁交給父層的輸出 */
public sealed interface CustomersOutput {

    /**
     * 開啟另一個畫面
     *
     * @property destination 要開啟的畫面
     */
    public data class Navigate(val destination: Destination) : CustomersOutput
}
