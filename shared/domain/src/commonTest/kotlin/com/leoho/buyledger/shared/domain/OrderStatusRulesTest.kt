package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlin.test.Test
import kotlin.test.assertEquals

/** 訂單可選的狀態與合併資格 */
class OrderStatusRulesTest {

    /** 已合併以外的九種狀態，依選單順序 */
    private val regularStatuses = listOf(
        OrderStatus.QUOTING,
        OrderStatus.CONFIRMED,
        OrderStatus.PURCHASED,
        OrderStatus.SHIPPING,
        OrderStatus.PARTIALLY_ARRIVED,
        OrderStatus.ARRIVED,
        OrderStatus.DELIVERED,
        OrderStatus.PICKED_UP,
        OrderStatus.CANCELLED,
    )

    /** 驗證目前是一般狀態時，依既有順序列出九種狀態，不含已合併 */
    @Test
    fun selectableStatuses_一般訂單_排除已合併() {
        // When
        val selectable = regularStatuses.map { it.selectableStatuses() }

        // Then
        assertEquals(List(9) { regularStatuses }, selectable)
    }

    /** 驗證已合併訂單的選單多一個已合併，排在最後 */
    @Test
    fun selectableStatuses_已合併訂單_包含已合併() {
        // Given
        val status = OrderStatus.MERGED

        // When
        val selectable = status.selectableStatuses()

        // Then
        assertEquals(regularStatuses + OrderStatus.MERGED, selectable)
    }

    /** 驗證只有已取消與已合併不可合併 */
    @Test
    fun canMerge_所有訂單狀態_僅取消與已合併不可合併() {
        // Given
        val examples = listOf(
            OrderStatus.QUOTING to true,
            OrderStatus.CONFIRMED to true,
            OrderStatus.PURCHASED to true,
            OrderStatus.SHIPPING to true,
            OrderStatus.PARTIALLY_ARRIVED to true,
            OrderStatus.ARRIVED to true,
            OrderStatus.DELIVERED to true,
            OrderStatus.PICKED_UP to true,
            OrderStatus.CANCELLED to false,
            OrderStatus.MERGED to false,
        )

        // When
        val mergeable = examples.map { (status, _) -> status to status.canMerge() }

        // Then
        assertEquals(examples, mergeable)
    }
}
