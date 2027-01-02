package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.Store

/**
 * 以 [environment] 的執行環境建立處理意圖一定失敗的 Store 並送出一個意圖，供測試確認錯誤送到哪個回報物件與內容
 *
 * 要在主執行緒呼叫
 *
 * @param environment 要使用的環境
 */
public fun triggerStoreReducerFault(environment: SharedEnvironment) {
    val store = Store(FaultInjectionReducer, environment.storeRuntime())
    store.send(Unit)
    store.close()
}

/** 處理意圖一定丟出例外的 reducer */
private object FaultInjectionReducer : Reducer<Unit, Unit, Unit> {

    /** 沒有內容的初始狀態 */
    override fun initialState() = Unit

    /**
     * 一律丟出例外；訊息帶有客戶名稱與金額，測試用來確認回報不含例外的訊息
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 不會返回
     * @throws IllegalStateException 一律丟出
     */
    override fun reduce(state: Unit, intent: Unit): Next<Unit, Unit, Unit> = error("客戶 Amy 的應收金額 300")
}
