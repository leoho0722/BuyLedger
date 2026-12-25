package com.leoho.buyledger.shared.presentation

import com.leoho.buyledger.shared.coremodel.OrderStatus

/**
 * 選單裡的一個訂單狀態
 *
 * 清單交給 Swift 時，元素不能直接是列舉，所以包成資料類別
 *
 * @property status 選了之後要改成的狀態
 */
public data class OrderStatusOption(val status: OrderStatus)

/**
 * 把狀態包成選單的選項
 *
 * @return 順序不變的選項
 */
internal fun List<OrderStatus>.toOptions(): List<OrderStatusOption> = map(::OrderStatusOption)
