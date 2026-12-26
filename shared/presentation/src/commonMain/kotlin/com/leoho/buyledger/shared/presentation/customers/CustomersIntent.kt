package com.leoho.buyledger.shared.presentation.customers

import com.leoho.buyledger.shared.coremodel.LedgerOrder

/** 客戶頁處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface CustomersIntent {

    /** 讀取失敗後使用者要求重試 */
    public data object RetryRequested : CustomersIntent

    /**
     * 使用者點選一位客戶
     *
     * @property name 客戶名稱
     */
    public data class CustomerTapped(val name: String) : CustomersIntent
}

/** 開始讀取訂單，Store 建立後立刻送出一次 */
internal data object Started : CustomersIntent

/**
 * 帳本查詢讀到訂單，還沒彙總
 *
 * @property orders 全部訂單
 */
internal data class OrdersReceived(val orders: List<LedgerOrder>) : CustomersIntent

/**
 * 訂單彙總完成
 *
 * @property customers 依畫面順序排列的客戶
 */
internal data class CustomersLoaded(val customers: List<CustomerItem>) : CustomersIntent

/** 讀取或彙總失敗 */
internal data object CustomersLoadFailed : CustomersIntent
