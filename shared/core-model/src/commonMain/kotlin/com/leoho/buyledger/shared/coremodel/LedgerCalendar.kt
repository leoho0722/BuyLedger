package com.leoho.buyledger.shared.coremodel

import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.LocalDate
import kotlinx.datetime.TimeZone
import kotlinx.datetime.TimeZoneContext
import kotlinx.datetime.atStartOfDayIn
import kotlinx.datetime.plus
import kotlinx.datetime.toLocalDateTime
import kotlin.time.Instant

/**
 * 公式計算日期時使用的時區與一週起始日；一律以西曆計算
 *
 * @property timeZone 判斷日期屬於哪一天的時區
 * @property firstWeekday 一週的第一天，編號和 Swift 的 `Calendar` 相同：1 是週日，2 是週一
 */
public data class LedgerCalendar(val timeZone: TimeZone, val firstWeekday: Int) {

    /**
     * 判斷時間在這個時區是哪一天
     *
     * @param instant 要判斷的時間
     * @return [instant] 在 [timeZone] 的日期
     */
    public fun localDate(instant: Instant): LocalDate = instant.toLocalDateTime(timeZone).date

    /**
     * 取得某一天在這個時區開始的時間
     *
     * @param date [timeZone] 的當地日期
     * @return [date] 開始的時間；日光節約時間跳過 00:00 的日子，是當天第一個存在的時間
     */
    public fun startOfDay(date: LocalDate): Instant = date.atStartOfDayIn(timeZone)

    /**
     * 時間加上以天或月計的間隔，當地的時刻不變
     *
     * 當月沒有那一天時取月底；結果落在日光節約時間結束而重複的那一小時時，沿用 [instant] 的時差
     *
     * @param value 要加的 [unit] 數量，負數是往前推
     * @param unit 以天或月為基礎的日期單位
     * @param instant 起算的時間
     * @return 加上間隔之後的時間
     */
    public fun adding(
        value: Int,
        unit: DateTimeUnit.DateBased,
        instant: Instant,
    ): Instant = instant.plus(value, unit, timeZone)

    /** 由平台提供的設定值建立日曆 */
    public companion object {

        /**
         * 以時區識別碼與週起始日建立日曆
         *
         * @param timeZoneId 時區識別碼，例如 `Asia/Taipei`
         * @param firstWeekday 一週的第一天，1 是週日，7 是週六
         * @return 建立好的日曆；查不到時區或 [firstWeekday] 不在 1 到 7 時是 `null`
         */
        public fun from(timeZoneId: String, firstWeekday: Int): LedgerCalendar? {
            if (firstWeekday !in 1..7) return null

            val timeZone = TimeZoneContext.System.getOrNull(timeZoneId) ?: return null
            return LedgerCalendar(timeZone, firstWeekday)
        }
    }
}
