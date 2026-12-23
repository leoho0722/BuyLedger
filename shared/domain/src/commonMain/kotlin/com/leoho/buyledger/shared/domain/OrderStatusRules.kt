package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.OrderStatus

/** 目前是這個狀態的訂單可以選的狀態，順序和 [OrderStatus] 相同；只有已合併的訂單能選已合併 */
public fun OrderStatus.selectableStatuses(): List<OrderStatus> =
    OrderStatus.entries.filter { it != OrderStatus.MERGED || this == OrderStatus.MERGED }

/** 這個狀態的訂單能不能進入合併流程；已合併與已取消的不行 */
public fun OrderStatus.canMerge(): Boolean = this != OrderStatus.MERGED && this != OrderStatus.CANCELLED
