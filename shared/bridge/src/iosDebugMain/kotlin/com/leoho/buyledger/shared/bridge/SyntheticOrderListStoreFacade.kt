package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.Store
import kotlinx.coroutines.flow.Flow

/**
 * Swift 使用的合成訂單清單 Store
 *
 * [send]、[takeOutputs] 與 [close] 在主執行緒呼叫
 *
 * @property store 實際處理意圖的 Store
 */
public class SyntheticOrderListStoreFacade internal constructor(
    private val store: Store<SyntheticOrderListState, SyntheticOrderListIntent, SyntheticOrderListOutput>,
) {

    /** 收集時先送出目前的狀態，之後狀態每次改變送出新值；關閉後不會結束 */
    public val state: Flow<SyntheticOrderListState> = store.state

    /** 送出過的輸出總數，改變時代表有輸出可取；關閉後不會結束 */
    public val outputSequence: Flow<Long> = store.outputSequence

    /**
     * 目前的狀態
     *
     * @return 最新的狀態；關閉後是最後的值
     */
    public fun currentState(): SyntheticOrderListState = store.state.value

    /**
     * 處理一個意圖，返回時狀態已經更新；關閉後沒有作用
     *
     * @param intent 要處理的意圖
     */
    public fun send(intent: SyntheticOrderListIntent) {
        store.send(intent)
    }

    /**
     * 取走等待中的輸出
     *
     * @return 依送出順序排列的輸出，取走後不再回傳
     */
    public fun takeOutputs(): List<SyntheticOrderListOutput> = store.takeOutputs()

    /** 停止建立列並丟棄還沒取走的輸出；可以重複呼叫 */
    public fun close() {
        store.close()
    }
}

/**
 * 建立合成訂單清單的 Store 並立刻開始建立列，用來量測大量資料的清單與驗證輸入
 *
 * 要在主執行緒呼叫
 *
 * @param environment 提供執行環境的共用物件
 * @param rowCount 清單的筆數
 * @return 列在背景建立中的新 Store，用完要呼叫 [SyntheticOrderListStoreFacade.close]
 */
public fun makeSyntheticOrderListStore(
    environment: SharedEnvironment,
    rowCount: Int,
): SyntheticOrderListStoreFacade {
    val store = Store(SyntheticOrderListReducer(rowCount), environment.storeRuntime())
    store.send(SyntheticOrderListIntent.RebuildRequested)
    return SyntheticOrderListStoreFacade(store)
}
