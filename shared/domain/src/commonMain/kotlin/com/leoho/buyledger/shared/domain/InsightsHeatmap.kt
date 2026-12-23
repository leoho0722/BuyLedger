package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import kotlin.time.Instant
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.LocalDate
import kotlinx.datetime.daysUntil
import kotlinx.datetime.isoDayNumber
import kotlinx.datetime.minus

/**
 * 近 8 週每天的下單筆數
 *
 * @property cells 有訂單的格子與筆數
 * @property maxCount 單日最高筆數；沒有訂單時為 1
 */
public data class InsightsHeatmap(val cells: Map<Key, Int>, val maxCount: Int) {

    /**
     * 熱力圖的一格
     *
     * @property week 第幾週，0 是最早的一週，7 是本週
     * @property weekday 星期幾，0 是週一，6 是週日
     */
    public data class Key(val week: Int, val weekday: Int)

    public companion object {

        /** 涵蓋的週數 */
        public const val WEEK_COUNT: Int = 8

        /**
         * 計算截至 [now] 所在那一週的下單筆數，全部訂單都計入
         *
         * 一週固定從週一開始，不使用 [LedgerCalendar.firstWeekday]
         */
        public fun calculate(orders: List<LedgerOrder>, now: Instant, calendar: LedgerCalendar): InsightsHeatmap {
            val thisMonday = calendar.localDate(now).monday
            val cells = orders
                .map { order ->
                    val date = calendar.localDate(order.date)
                    val weeksAgo = date.monday.daysUntil(thisMonday) / 7
                    Key(week = WEEK_COUNT - 1 - weeksAgo, weekday = date.dayOfWeek.isoDayNumber - 1)
                }
                .filter { it.week in 0 until WEEK_COUNT }
                .groupingBy { it }
                .eachCount()
            return InsightsHeatmap(cells = cells, maxCount = cells.values.maxOrNull() ?: 1)
        }

        /** 同一週的週一 */
        private val LocalDate.monday: LocalDate
            get() = minus(dayOfWeek.isoDayNumber - 1, DateTimeUnit.DAY)
    }
}
