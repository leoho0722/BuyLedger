package com.leoho.buyledger.shared.presentation.customers

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立客戶頁的 Store 並立刻開始讀取訂單，不等畫面出現；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param orders 全部訂單的查詢
 * @param nameCollator 客戶名稱的排序規則
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeCustomersStore(
    runtime: StoreRuntime,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    nameCollator: NameCollator,
): Store<CustomersState, CustomersIntent, CustomersOutput> =
    Store(CustomersReducer(orders, nameCollator), runtime).also { it.send(Started) }
