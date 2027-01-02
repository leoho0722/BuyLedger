package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.isoDayNumber
import kotlinx.datetime.minus
import kotlinx.datetime.plus
import kotlin.time.Instant

/** 訂單清單的日期區間 */
public enum class OrderListDatePeriod {

    /** 不限日期 */
    ALL,

    /** 本週，一週從哪一天開始照裝置的曆法 */
    THIS_WEEK,

    /** 本月 */
    THIS_MONTH,

    /** 上個月 */
    LAST_MONTH,
}

/**
 * 區間涵蓋的時間
 *
 * @param now 現在時間
 * @param calendar 判斷週與月的曆法
 * @return 含起點、不含終點的時間範圍；不限日期時為 `null`
 */
internal fun OrderListDatePeriod.range(now: Instant, calendar: LedgerCalendar): OpenEndRange<Instant>? {
    val today = calendar.localDate(now)
    val monthStart = today.minus(today.day - 1, DateTimeUnit.DAY)
    return when (this) {
        OrderListDatePeriod.ALL -> null

        OrderListDatePeriod.THIS_WEEK -> {
            // 曆法設定的週起始日以 1 代表週日，ISO 的週日是 7
            val weekday = today.dayOfWeek.isoDayNumber % 7 + 1
            val weekStart = today.minus((weekday - calendar.firstWeekday + 7) % 7, DateTimeUnit.DAY)
            calendar.startOfDay(weekStart)..<calendar.startOfDay(weekStart.plus(7, DateTimeUnit.DAY))
        }

        OrderListDatePeriod.THIS_MONTH ->
            calendar.startOfDay(monthStart)..<calendar.startOfDay(monthStart.plus(1, DateTimeUnit.MONTH))

        OrderListDatePeriod.LAST_MONTH ->
            calendar.startOfDay(monthStart.minus(1, DateTimeUnit.MONTH))..<calendar.startOfDay(monthStart)
    }
}
