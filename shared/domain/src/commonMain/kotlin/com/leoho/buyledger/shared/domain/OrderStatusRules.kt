package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.OrderStatus

/**
 * 列出目前是這個狀態的訂單可以選的狀態；只有已合併的訂單能選已合併
 *
 * @return 可以選的狀態，順序和 [OrderStatus] 相同
 */
public fun OrderStatus.selectableStatuses(): List<OrderStatus> =
    OrderStatus.entries.filter { it != OrderStatus.MERGED || this == OrderStatus.MERGED }

/**
 * 判斷這個狀態的訂單能不能進入合併流程
 *
 * @return 已合併與已取消時為 `false`，其他狀態為 `true`
 */
public fun OrderStatus.canMerge(): Boolean = this != OrderStatus.MERGED && this != OrderStatus.CANCELLED
