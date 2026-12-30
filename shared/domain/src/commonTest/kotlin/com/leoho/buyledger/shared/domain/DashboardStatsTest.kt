package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlinx.datetime.TimeZone
import kotlinx.datetime.TimeZoneContext
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 總覽統計的單元測試，只放 `dashboard-stats` 對照檔沒有的案例 */
class DashboardStatsTest {

    /** 上月的訂單日期 */
    private val novemberDate = Instant.parse("2026-11-15T00:00:00Z")

    /** 本月的訂單日期 */
    private val decemberDate = Instant.parse("2026-12-15T00:00:00Z")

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

    /** 驗證合併後的訂單取消時，仍是已確認狀態的來源訂單也不計入營業額 */
    @Test
    fun calculate_合併後的訂單已取消_來源維持不計入() {
        // Given
        val sources = listOf("A", "B").map { makeOrder(id = it, date = decemberDate, chargedAmount = decimal("100")) }
        val merged = makeOrder(id = "M", date = decemberDate, chargedAmount = decimal("200"))
            .copy(status = OrderStatus.CANCELLED, mergedSourceIds = listOf("A", "B"))

        // When
        val stats = calculateDecember(sources + merged)

        // Then
        assertEquals(BigDecimal.ZERO, stats.revenue)
        assertEquals(0, stats.orderCount)
    }

    // spectra-scenario: analytics-trend-comparison / A whole percentage is not reported one lower
    // spectra-scenario: analytics-trend-comparison / Goal percentages at the boundaries
    // spectra-scenario: analytics-trend-comparison / Goal percentages at the boundaries / goal percentages
    /** 驗證月目標百分比捨去小數並夾在 0 到 100，剛好是整數的百分比不會少 1，接近 100 時不進位 */
    @Test
    fun calculate_各種獲利與目標_百分比捨去小數並夾在範圍內() {
        // Given
        val cases = listOf(
            Triple("2900", "10000", 29),
            Triple("5700", "10000", 57),
            Triple("999", "1000", 99),
            Triple("1", "3", 33),
            Triple("2000", "1000", 100),
            Triple("-500", "1000", 0),
            Triple("2000", "0", 0),
        )

        for ((profit, goal, expected) in cases) {
            // When
            val stats = calculateDecember(
                orders = listOf(makeOrder(date = decemberDate, chargedAmount = decimal(profit))),
                monthlyGoal = decimal(goal),
            )

            // Then
            assertEquals(expected, stats.goalPercent, "獲利 $profit，目標 $goal")
        }
    }

    // spectra-scenario: analytics-trend-comparison / A negative ratio rounds away from zero
    // spectra-scenario: analytics-trend-comparison / A ratio that terminates within ten places
    /** 驗證成長率捨入到小數 10 位：獲利由 300 降為 100 是 -0.6666666667，營業額由 200 升為 300 是 0.5 */
    @Test
    fun calculate_成長率除不盡_捨入到小數10位() {
        // Given
        val decliningOrders = listOf(
            makeOrder(id = "previous", date = novemberDate, chargedAmount = decimal("300")),
            makeOrder(id = "current", date = decemberDate, chargedAmount = decimal("100")),
        )
        val growingOrders = listOf(
            makeOrder(id = "previous", date = novemberDate, chargedAmount = decimal("200")),
            makeOrder(id = "current", date = decemberDate, chargedAmount = decimal("300")),
        )

        // When
        val declining = calculateDecember(decliningOrders)
        val growing = calculateDecember(growingOrders)

        // Then
        assertEquals(decimal("-0.6666666667"), declining.profitGrowth)
        assertEquals(decimal("0.5"), growing.revenueGrowth)
    }

    /** 驗證本月成本包含商品成本、運費與以售價計算的費用，獲利與毛利率依這個成本計算 */
    @Test
    fun calculate_訂單有運費與費用_成本獲利毛利率都計入() {
        // Given
        val fee = makeRateFee(value = decimal("0.03"))
        val order = makeOrder(
            date = decemberDate,
            itemCost = decimal("500"),
            chargedAmount = decimal("2000"),
            feeEntries = listOf(fee),
        ).copy(domesticShipping = decimal("40"))

        // When
        val stats = calculateDecember(listOf(order))

        // Then
        assertEquals(decimal("600"), stats.cost)
        assertEquals(decimal("1400"), stats.profit)
        assertEquals(decimal("0.7"), stats.margin)
    }

    /** 驗證毛利率差由兩個已捨入的毛利率相減，不再捨入一次：0.3333333333 減 0.6666666667 */
    @Test
    fun calculate_兩個月的毛利率除不盡_差是已捨入毛利率相減() {
        // Given
        val amount = decimal("300")
        val orders = listOf(
            makeOrder(id = "previous", date = novemberDate, itemCost = decimal("100"), chargedAmount = amount),
            makeOrder(id = "current", date = decemberDate, itemCost = decimal("200"), chargedAmount = amount),
        )

        // When
        val stats = calculateDecember(orders)

        // Then
        assertEquals(decimal("0.3333333333"), stats.margin)
        assertEquals(decimal("-0.3333333334"), stats.marginDelta)
    }

    /** 驗證合併結果又被合併時，只有最後一次的合併結果計入營業額與筆數 */
    @Test
    fun calculate_連續合併_只計入最後的合併結果() {
        // Given
        val orders = listOf(
            makeOrder(id = "A", date = decemberDate, chargedAmount = decimal("100")),
            makeOrder(id = "B", date = decemberDate, chargedAmount = decimal("200")),
            makeOrder(id = "M1", date = decemberDate, chargedAmount = decimal("300"))
                .copy(mergedSourceIds = listOf("A", "B")),
            makeOrder(id = "C", date = decemberDate, chargedAmount = decimal("400")),
            makeOrder(id = "M2", date = decemberDate, chargedAmount = decimal("700"))
                .copy(mergedSourceIds = listOf("M1", "C")),
        )

        // When
        val stats = calculateDecember(orders)

        // Then
        assertEquals(decimal("700"), stats.revenue)
        assertEquals(1, stats.orderCount)
    }

    /**
     * 以 2026 年 12 月為本月計算統計
     *
     * @param orders 全部訂單
     * @param monthlyGoal 月目標金額；0 表示未設定
     * @return 計算的結果，月份以 UTC 劃分
     */
    private fun calculateDecember(
        orders: List<LedgerOrder>,
        monthlyGoal: BigDecimal = BigDecimal.ZERO,
    ): DashboardStats = DashboardStats.calculate(
        orders = orders,
        monthlyGoal = monthlyGoal,
        now = Instant.parse("2026-12-20T00:00:00Z"),
        calendar = LedgerCalendar(TimeZone.UTC, firstWeekday = 1),
    )
}
