package com.leoho.buyledger.shared.presentation

import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.LocalDate
import kotlinx.datetime.minus

/** 訂單日期區段和今天的關係，畫面依它決定標題的寫法 */
public enum class OrderDayKind {

    /** 今天 */
    TODAY,

    /** 昨天 */
    YESTERDAY,

    /** 今年的其他日子 */
    SAME_YEAR,

    /** 其他年份 */
    OTHER_YEAR,
}

/**
 * 判斷日期和今天的關係
 *
 * @param day 區段的日期
 * @param today 今天
 * @return 日期的種類
 */
internal fun orderDayKind(day: LocalDate, today: LocalDate): OrderDayKind = when {
    day == today -> OrderDayKind.TODAY
    day == today.minus(1, DateTimeUnit.DAY) -> OrderDayKind.YESTERDAY
    day.year == today.year -> OrderDayKind.SAME_YEAR
    else -> OrderDayKind.OTHER_YEAR
}
