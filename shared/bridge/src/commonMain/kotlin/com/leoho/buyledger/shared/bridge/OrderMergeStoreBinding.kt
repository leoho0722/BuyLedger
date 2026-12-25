package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeIntent
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeOutput
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeState
import com.leoho.buyledger.shared.presentation.ordermerge.makeOrderMergeStore
import org.koin.core.Koin

/**
 * 建立合併訂單畫面的 Store
 *
 * @param primaryId 主訂單編號
 * @return 已經開始讀取訂單的新 Store
 */
internal fun Koin.buildOrderMergeStore(primaryId: String): Store<OrderMergeState, OrderMergeIntent, OrderMergeOutput> =
    makeOrderMergeStore(
        runtime = get(),
        primaryId = primaryId,
        orders = get<LedgerQueries>().orders,
        orderEdits = get(),
        clock = get(),
        calendarSource = get(),
    )
