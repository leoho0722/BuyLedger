package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.presentation.Store
import kotlinx.coroutines.flow.Flow

/**
 * Swift 使用的 App 層級 Store
 *
 * [send]、[takeOutputs] 與 [close] 在主執行緒呼叫
 *
 * @property store 實際處理意圖的 Store
 */
public class AppSessionStoreFacade internal constructor(
    private val store: Store<AppSessionState, AppSessionIntent, AppSessionOutput>,
) {

    /** 收集時先送出目前的狀態，之後狀態每次改變送出新值；關閉後不會結束 */
    public val state: Flow<AppSessionState> = store.state

    /** 送出過的輸出總數，改變時代表有輸出可取；關閉後不會結束 */
    public val outputSequence: Flow<Long> = store.outputSequence

    /**
     * 目前的狀態
     *
     * @return 最新的狀態；關閉後是最後的值
     */
    public fun currentState(): AppSessionState = store.state.value

    /**
     * 處理一個意圖，返回時狀態已經更新；關閉後沒有作用
     *
     * @param intent 要處理的意圖
     */
    public fun send(intent: AppSessionIntent) {
        store.send(intent)
    }

    /**
     * 取走等待中的輸出
     *
     * @return 依送出順序排列的輸出，取走後不再回傳
     */
    public fun takeOutputs(): List<AppSessionOutput> = store.takeOutputs()

    /** 停止接收並丟棄還沒取走的輸出；可以重複呼叫 */
    public fun close() {
        store.close()
    }
}

/**
 * 包住已經建好的 Store
 *
 * @param store App 層級的 Store
 * @return 供 Swift 使用的外觀類別
 */
public fun makeAppSessionStoreFacade(
    store: Store<AppSessionState, AppSessionIntent, AppSessionOutput>,
): AppSessionStoreFacade = AppSessionStoreFacade(store)
