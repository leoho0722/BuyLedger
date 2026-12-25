package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditState
import com.leoho.buyledger.shared.presentation.orderedit.makeOrderEditStore
import org.koin.core.Koin

/**
 * 建立訂單表單的 Store
 *
 * @param seed 開啟表單的方式
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildOrderEditStore(seed: OrderEditSeed): Store<OrderEditState, OrderEditIntent, OrderEditOutput> {
    val queries = get<LedgerQueries>()
    return makeOrderEditStore(
        runtime = get(),
        seed = seed,
        orders = queries.orders,
        campaigns = queries.campaigns,
        lookups = queries.lookups,
        orderEdits = get(),
        lookupEdits = get(),
        currencyCatalog = get(),
        preferences = get(),
        calendarSource = get(),
        stagedPhotos = get(),
        clock = get(),
        idGenerator = get(),
        nameCollator = get(),
    )
}
