package com.leoho.buyledger.shared.presentation.ordermerge

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlin.time.Clock

/**
 * 建立合併訂單畫面的 Store 並立刻開始讀取訂單；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param primaryId 主訂單編號
 * @param orders 全部訂單的查詢
 * @param orderEdits 讀取點選的兩筆訂單
 * @param clock 建立候選區段的時間
 * @param calendarSource 候選區段的曆法
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeOrderMergeStore(
    runtime: StoreRuntime,
    primaryId: String,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    orderEdits: OrderEdits,
    clock: Clock,
    calendarSource: LedgerCalendarSource,
): Store<OrderMergeState, OrderMergeIntent, OrderMergeOutput> {
    val effects = OrderMergeEffects(orderEdits, clock, calendarSource)
    return Store(OrderMergeReducer(primaryId, orders, effects), runtime).also { it.send(Started) }
}
