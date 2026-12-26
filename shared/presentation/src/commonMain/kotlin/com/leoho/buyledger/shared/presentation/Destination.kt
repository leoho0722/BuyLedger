package com.leoho.buyledger.shared.presentation

/** 開啟另一個畫面的目的地，兩個平台解讀同一份 */
public sealed interface Destination {

    /**
     * 只列出一位客戶訂單的訂單清單
     *
     * @property customerName 客戶名稱
     */
    public data class OrdersOfCustomer(val customerName: String) : Destination
}
