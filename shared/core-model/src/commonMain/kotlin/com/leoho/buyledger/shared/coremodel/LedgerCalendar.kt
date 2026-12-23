package com.leoho.buyledger.shared.coremodel

import kotlin.time.Instant
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.LocalDate
import kotlinx.datetime.TimeZone
import kotlinx.datetime.atStartOfDayIn
import kotlinx.datetime.plus
import kotlinx.datetime.toLocalDateTime

/**
 * 公式計算日期時使用的時區與一週起始日；一律以西曆計算
 *
 * @property timeZone 判斷日期屬於哪一天的時區
 * @property firstWeekday 一週的第一天，編號和 Swift 的 `Calendar` 相同：1 是週日，2 是週一
 */
public data class LedgerCalendar(val timeZone: TimeZone, val firstWeekday: Int) {

    /** [instant] 在這個時區是哪一天 */
    public fun localDate(instant: Instant): LocalDate = instant.toLocalDateTime(timeZone).date

    /** [date] 在這個時區開始的時間；日光節約時間跳過 00:00 的日子，是當天第一個存在的時間 */
    public fun startOfDay(date: LocalDate): Instant = date.atStartOfDayIn(timeZone)

    /**
     * [instant] 加上 [value] 天或月，當地的時刻不變；當月沒有那一天時取月底
     *
     * 結果落在日光節約時間結束而重複的那一小時時，沿用 [instant] 的時差
     */
    public fun adding(value: Int, unit: DateTimeUnit.DateBased, instant: Instant): Instant =
        instant.plus(value, unit, timeZone)
}
