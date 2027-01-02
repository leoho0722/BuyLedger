package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementState
import com.leoho.buyledger.shared.presentation.lookups.ordersources.makeOrderSourceManagementStore
import org.koin.core.Koin

/**
 * 建立訂單來源管理畫面的 Store
 *
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildOrderSourceManagementStore():
    Store<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
    makeOrderSourceManagementStore(
        runtime = get(),
        lookups = get<LedgerQueries>().lookups,
        edits = get(),
        nameCollator = get(),
    )
