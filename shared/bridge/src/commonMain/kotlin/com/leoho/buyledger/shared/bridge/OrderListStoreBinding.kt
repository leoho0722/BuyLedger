package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.shared.presentation.orderlist.makeOrderListStore
import org.koin.core.Koin

/**
 * 建立訂單清單的 Store
 *
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildOrderListStore(): Store<OrderListState, OrderListIntent, OrderListOutput> {
    val queries = get<LedgerQueries>()
    return makeOrderListStore(
        runtime = get(),
        orders = queries.orders,
        campaigns = queries.campaigns,
        lookups = queries.lookups,
        edits = get(),
        preferences = get(),
        environmentEvents = get(),
        clock = get(),
        calendarSource = get(),
        nameCollator = get(),
    )
}
