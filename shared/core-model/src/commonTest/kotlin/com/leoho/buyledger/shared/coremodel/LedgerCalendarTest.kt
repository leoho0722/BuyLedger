package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.LocalDate
import kotlinx.datetime.TimeZoneContext

/** `LedgerCalendar` 的單元測試 */
class LedgerCalendarTest {

    /** 台北時區的日曆，一週從週一開始 */
    private val taipei = LedgerCalendar(TimeZoneContext.System.get("Asia/Taipei"), firstWeekday = 2)

    /** 紐約時區的日曆，一週從週日開始 */
    private val newYork = LedgerCalendar(TimeZoneContext.System.get("America/New_York"), firstWeekday = 1)

    /** 驗證同一個時間在不同時區屬於不同的日期 */
    @Test
    fun localDate_兩個時區_各自屬於當地的日期() {
        // Given
        val instant = Instant.parse("2026-05-01T02:00:00Z")

        // When / Then
        assertEquals(LocalDate(2026, 5, 1), taipei.localDate(instant))
        assertEquals(LocalDate(2026, 4, 30), newYork.localDate(instant))
    }

    /** 驗證一天從當地的 00:00 開始 */
    @Test
    fun startOfDay_台北_是當地的零點() {
        assertEquals(Instant.parse("2026-04-30T16:00:00Z"), taipei.startOfDay(LocalDate(2026, 5, 1)))
    }

    /** 驗證減一個月時，當月沒有那一天就取月底 */
    @Test
    fun adding_上個月沒有那一天_取月底() {
        // Given
        val instant = Instant.parse("2026-03-31T04:00:00Z")

        // When
        val result = taipei.adding(-1, DateTimeUnit.MONTH, instant)

        // Then
        assertEquals(Instant.parse("2026-02-28T04:00:00Z"), result)
    }

    /** 驗證跨過日光節約時間時當地的時刻不變，實際間隔是 23 小時 */
    @Test
    fun adding_跨過日光節約時間_當地時刻不變() {
        // Given
        val noonBeforeChange = Instant.parse("2026-03-07T17:00:00Z")

        // When
        val result = newYork.adding(1, DateTimeUnit.DAY, noonBeforeChange)

        // Then
        assertEquals(Instant.parse("2026-03-08T16:00:00Z"), result)
    }

    /** 驗證結果落在重複的那一小時時沿用原本的時差；2026-11-01 在紐約有兩個 01:30 */
    @Test
    fun adding_結果是重複的時刻_沿用原本的時差() {
        // Given
        val inDaylightTime = Instant.parse("2027-05-01T01:30:00-04:00")
        val inStandardTime = Instant.parse("2027-01-01T01:30:00-05:00")

        // When
        val fromDaylightTime = newYork.adding(-6, DateTimeUnit.MONTH, inDaylightTime)
        val fromStandardTime = newYork.adding(-2, DateTimeUnit.MONTH, inStandardTime)

        // Then
        assertEquals(Instant.parse("2026-11-01T01:30:00-04:00"), fromDaylightTime)
        assertEquals(Instant.parse("2026-11-01T01:30:00-05:00"), fromStandardTime)
    }
}
