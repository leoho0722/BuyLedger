package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立訂單詳情的 Store 並立刻開始讀取訂單；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param orderId 要顯示的訂單編號
 * @param orders 全部訂單的查詢
 * @param orderEdits 讀取與寫入訂單
 * @param nameCollator 費用項目名稱的排序規則
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeOrderDetailStore(
    runtime: StoreRuntime,
    orderId: String,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    orderEdits: OrderEdits,
    nameCollator: NameCollator,
): Store<OrderDetailState, OrderDetailIntent, OrderDetailOutput> {
    val effects = OrderDetailEffects(orderId, orderEdits, nameCollator)
    return Store(OrderDetailReducer(orderId, orders, effects), runtime).also { it.send(Started) }
}
