package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailIntent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailOutput
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailState
import com.leoho.buyledger.shared.presentation.orderdetail.makeOrderDetailStore
import org.koin.core.Koin

/**
 * 建立訂單詳情的 Store
 *
 * @param orderId 要顯示的訂單編號
 * @return 已經開始讀取訂單的新 Store
 */
internal fun Koin.buildOrderDetailStore(orderId: String): Store<OrderDetailState, OrderDetailIntent, OrderDetailOutput> =
    makeOrderDetailStore(
        runtime = get(),
        orderId = orderId,
        orders = get<LedgerQueries>().orders,
        orderEdits = get(),
        nameCollator = get(),
    )
