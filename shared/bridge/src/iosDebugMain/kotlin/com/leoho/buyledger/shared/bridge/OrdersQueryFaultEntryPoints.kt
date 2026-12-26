package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.OrdersQueryLoader
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import org.koin.dsl.module

/** 決定訂單查詢的每次讀取要不要失敗；由 Swift 實作，啟動參數的意思才只有一份 */
public interface OrdersQueryFault {

    /**
     * 每次讀取之前呼叫一次；要先延遲再失敗時，等完才返回
     *
     * @return 這次讀取是否失敗；`false` 時照常讀取資料庫
     */
    public suspend fun shouldFail(): Boolean
}

/**
 * 讓 [environment] 的訂單查詢依 [fault] 失敗，供 UI 測試顯示讀取失敗的畫面
 *
 * 只取代查詢的讀取，匯入、切換、比對與寫回直接使用 repository，不受影響。要在建立任何 Store 之前呼叫：
 * 查詢建立之後不再改變讀取的方式
 *
 * @param environment 要注入故障的環境
 * @param fault 決定每次讀取要不要失敗
 */
public fun injectOrdersQueryFault(environment: SharedEnvironment, fault: OrdersQueryFault) {
    val loader = environment.koin.get<OrdersQueryLoader>()
    val faultyLoader = OrdersQueryLoader {
        if (fault.shouldFail()) {
            PersistenceResult.Failure(PersistenceFailure.FetchFailed(IllegalStateException("注入的讀取失敗")))
        } else {
            loader.load()
        }
    }
    // 後載入的定義取代原本的 `OrdersQueryLoader`
    environment.koin.loadModules(listOf(module { single<OrdersQueryLoader> { faultyLoader } }))
}
