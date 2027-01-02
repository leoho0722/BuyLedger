package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus

/**
 * 挑出計入營收的訂單
 *
 * 總覽的損益、分析的走勢與成本結構、客戶的累計消費都用這個範圍
 *
 * @return 已實現，而且沒有被合併到清單中其他訂單的訂單，順序不變
 */
public fun List<LedgerOrder>.revenueAttributionOrders(): List<LedgerOrder> {
    val mergedSourceIds = flatMap { it.mergedSourceIds }.toSet()
    return filter { it.status in OrderStatus.realizedStatuses && it.id !in mergedSourceIds }
}

/** 是否計入類別獲利；以合併前的訂單計算，合併產生的訂單不計入 */
public val LedgerOrder.isCountedInCategoryBreakdown: Boolean
    get() = !isMergeResult && (status in OrderStatus.realizedStatuses || status == OrderStatus.MERGED)
