package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.datetime.TimeZoneContext

/** 總覽統計劃分月份的單元測試；其他規則由 `dashboard-stats` 對照檔驗證 */
class DashboardStatsTest {

    // spectra-scenario: kmp-shared-module / The same instant in two time zones
    /** 驗證同一個時間在台北是 12 月、在洛杉磯是 11 月，分別算進本月與上月 */
    @Test
    fun calculate_月底的同一個時間_依時區算進本月或上月() {
        // Given
        val orders = listOf(
            makeOrder(date = Instant.parse("2026-11-30T17:30:00Z"), chargedAmount = decimal("100")),
        )
        val calendars = listOf("Asia/Taipei", "America/Los_Angeles").map {
            LedgerCalendar(TimeZoneContext.System.get(it), firstWeekday = 1)
        }

        // When
        val stats = calendars.map { calendar ->
            DashboardStats.calculate(
                orders = orders,
                monthlyGoal = BigDecimal.ZERO,
                now = Instant.parse("2026-12-03T12:00:00Z"),
                calendar = calendar,
            )
        }

        // Then
        assertEquals(listOf(decimal("100"), BigDecimal.ZERO), stats.map(DashboardStats::revenue))
        assertEquals(listOf(listOf(0.0, 100.0), listOf(100.0, 0.0)), stats.map { it.sparkline.takeLast(2) })
    }
}
