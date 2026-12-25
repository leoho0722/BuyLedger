package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueryLoader
import com.leoho.buyledger.shared.debugsupport.LedgerQueryFault
import com.leoho.buyledger.shared.debugsupport.makeFaultyLedgerQueryLoader
import org.koin.dsl.module

/**
 * 讓 [environment] 的帳本查詢依 [fault] 失敗，供 UI 測試顯示讀取失敗的畫面
 *
 * 只取代查詢的讀取，匯入、切換、比對與寫回直接使用 repository，不受影響。要在建立任何 Store 之前呼叫：
 * 查詢建立之後不再改變讀取的方式
 *
 * @param environment 要注入故障的環境
 * @param fault 決定每次讀取要不要失敗
 */
public fun injectLedgerQueryFault(environment: SharedEnvironment, fault: LedgerQueryFault) {
    val faultyLoader = makeFaultyLedgerQueryLoader(environment.koin.get(), fault)
    // 後載入的定義取代原本的 `LedgerQueryLoader`
    environment.koin.loadModules(listOf(module { single<LedgerQueryLoader> { faultyLoader } }))
}
