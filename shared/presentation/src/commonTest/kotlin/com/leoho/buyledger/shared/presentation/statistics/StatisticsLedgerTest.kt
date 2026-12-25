package com.leoho.buyledger.shared.presentation.statistics

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals

/** 測試帳本內容包裝的比較與文字表示 */
class StatisticsLedgerTest {

    /** 一筆訂單 */
    private val orders = listOf(
        makeLedgerOrder(id = "1", chargedAmount = "1000", date = taipeiTime("2026-05-03T12:00:00")),
    )

    /** 一個開團 */
    private val campaigns = listOf(makeCampaign("A團"))

    /** 驗證兩個清單是同一個實例時相等，雜湊值也相同 */
    @Test
    fun equals_同一組清單_相等() {
        // Given
        val ledger = StatisticsLedger(orders, campaigns)

        // When
        val same = StatisticsLedger(orders, campaigns)

        // Then
        assertEquals(ledger, same)
        assertEquals(ledger.hashCode(), same.hashCode())
    }

    /** 驗證任一個清單內容相同但不是同一個實例時不相等 */
    @Test
    fun equals_內容相同但不是同一個清單_不相等() {
        // Given
        val ledger = StatisticsLedger(orders, campaigns)

        // When
        val copiedOrders = StatisticsLedger(orders.toList(), campaigns)
        val copiedCampaigns = StatisticsLedger(orders, campaigns.toList())

        // Then
        assertEquals(orders, copiedOrders.orders)
        assertNotEquals(ledger, copiedOrders)
        assertNotEquals(ledger, copiedCampaigns)
    }

    /** 驗證文字表示只有筆數，沒有客戶名稱與其他訂單內容 */
    @Test
    fun toString_含有客戶名稱的訂單_只寫出筆數() {
        // Given
        val ledger = StatisticsLedger(orders, campaigns)

        // When
        val text = ledger.toString()

        // Then
        assertEquals("StatisticsLedger(orders=1, campaigns=1)", text)
    }
}
