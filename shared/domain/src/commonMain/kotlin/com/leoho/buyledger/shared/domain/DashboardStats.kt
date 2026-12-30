package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.minus
import kotlinx.datetime.yearMonth
import kotlin.time.Instant

/**
 * 總覽頁的本月統計與走勢
 *
 * @property revenue 本月營業額
 * @property cost 本月成本
 * @property profit 本月淨獲利
 * @property margin 本月毛利率；沒有營業額時為 0
 * @property activeCount 進行中的訂單筆數，不限本月
 * @property orderCount 本月計入營收的訂單筆數
 * @property goal 月目標金額；0 表示未設定
 * @property goalProgress 達成月目標的比例，0 到 1，只用於進度條長度
 * @property goalPercent 達成月目標的整數百分比，0 到 100，小數捨去；未設定目標時為 0
 * @property sparkline 近 12 個月的淨獲利，由舊到新，只用於走勢圖
 * @property recentOrders 最近 4 筆訂單
 * @property revenueGrowth 營業額相對上月的成長率；上月為 0 時為 `null`
 * @property costGrowth 成本相對上月的成長率；上月為 0 時為 `null`
 * @property profitGrowth 淨獲利相對上月的成長率；上月為 0 時為 `null`
 * @property marginDelta 毛利率減去上月的毛利率，0.024 是 2.4 個百分點；上月沒有計入營收的訂單時為 `null`
 */
public data class DashboardStats(
    val revenue: BigDecimal,
    val cost: BigDecimal,
    val profit: BigDecimal,
    val margin: BigDecimal,
    val activeCount: Int,
    val orderCount: Int,
    val goal: BigDecimal,
    val goalProgress: Double,
    val goalPercent: Int,
    val sparkline: List<Double>,
    val recentOrders: List<LedgerOrder>,
    val revenueGrowth: BigDecimal?,
    val costGrowth: BigDecimal?,
    val profitGrowth: BigDecimal?,
    val marginDelta: BigDecimal?,
) {

    /** 總覽統計的計算 */
    public companion object {

        /** [sparkline] 涵蓋的月數，含本月 */
        private const val SPARKLINE_MONTHS = 12

        /** [recentOrders] 最多列出的訂單筆數 */
        private const val RECENT_ORDER_COUNT = 4

        /**
         * 計算總覽頁的本月統計與走勢
         *
         * @param orders 全部訂單；本月金額、筆數與走勢只計 [revenueAttributionOrders]
         * @param monthlyGoal 月目標金額；0 表示未設定
         * @param now 目前時間，所在的月份是本月
         * @param calendar 劃分月份的時區
         * @return 本月統計、近 12 個月走勢與最近的訂單
         */
        public fun calculate(
            orders: List<LedgerOrder>,
            monthlyGoal: BigDecimal,
            now: Instant,
            calendar: LedgerCalendar,
        ): DashboardStats {
            val summariesByMonth = orders
                .revenueAttributionOrders()
                .groupBy({ calendar.localDate(it.date).yearMonth }, { it.summary })
            val thisMonth = calendar.localDate(now).yearMonth
            // 由新到舊，第一個是本月
            val months = List(SPARKLINE_MONTHS) { offset ->
                MonthlyTotals(summariesByMonth[thisMonth.minus(offset, DateTimeUnit.MONTH)].orEmpty())
            }
            val current = months[0]
            val previous = months[1]

            return DashboardStats(
                revenue = current.revenue,
                cost = current.cost,
                profit = current.profit,
                margin = current.margin,
                activeCount = orders.activeOrderCount(),
                orderCount = current.orderCount,
                goal = monthlyGoal,
                goalProgress = displayRatio(current.profit, monthlyGoal).coerceIn(0.0, 1.0),
                goalPercent = goalPercent(current.profit, monthlyGoal),
                sparkline = months.reversed().map { it.profit.toDisplayDouble() },
                recentOrders = orders.sortedWith(LedgerReadOrder).take(RECENT_ORDER_COUNT),
                revenueGrowth = growth(current.revenue, previous.revenue),
                costGrowth = growth(current.cost, previous.cost),
                profitGrowth = growth(current.profit, previous.profit),
                marginDelta = if (previous.orderCount == 0) null else current.margin - previous.margin,
            )
        }

        /**
         * 本月淨獲利達成月目標的整數百分比
         *
         * @param profit 本月淨獲利
         * @param goal 月目標金額；0 表示未設定
         * @return 0 到 100，小數捨去；[goal] 為 0 時是 0
         */
        private fun goalPercent(profit: BigDecimal, goal: BigDecimal): Int {
            if (goal.isZero()) return 0
            return LedgerDecimal
                .wholePercent(profit, goal)
                .coerceIn(BigDecimal.ZERO, BigDecimal.fromInt(100))
                .intValue(exactRequired = true)
        }
    }

    /**
     * 一個月的合計
     *
     * @param summaries 這個月計入營收的各訂單收款、成本與獲利
     */
    private class MonthlyTotals(summaries: List<OrderSummary>) {

        /** 營業額 */
        val revenue = summaries.total(OrderSummary::revenue)

        /** 成本 */
        val cost = summaries.total(OrderSummary::totalCost)

        /** 淨獲利 */
        val profit = summaries.total(OrderSummary::profit)

        /** 毛利率；沒有營業額時為 0 */
        val margin = margin(profit, revenue)

        /** 訂單筆數 */
        val orderCount = summaries.size
    }
}

/**
 * 進行中的訂單筆數，不限月份
 *
 * @return 狀態屬於 [OrderStatus.activeStatuses] 的筆數
 */
public fun List<LedgerOrder>.activeOrderCount(): Int = count { it.status in OrderStatus.activeStatuses }
