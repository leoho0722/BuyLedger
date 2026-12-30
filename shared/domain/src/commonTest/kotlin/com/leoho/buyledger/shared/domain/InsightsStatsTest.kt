package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.domain.OrderSummary.CostKind
import com.leoho.buyledger.shared.domain.OrderSummary.CostLine
import kotlinx.datetime.TimeZone
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 分析統計的單元測試，只放 `insights-stats` 對照檔沒有的案例 */
class InsightsStatsTest {

    /** 驗證類別與費用只有寫法不同時合成一項，採用第一次出現的寫法 */
    @Test
    fun calculate_類別與費用名稱的兩種寫法_各自合成一項() {
        // Given
        val orders = listOf(COMPOSED_NAME, DECOMPOSED_NAME).map { name ->
            makeOrder(
                id = name,
                chargedAmount = decimal("100"),
                categories = listOf(name),
                feeEntries = listOf(makeRateFee(name, decimal("0.1"))),
            )
        }

        // When
        val stats = calculateStats(orders)

        // Then
        assertEquals(listOf(InsightsCategory(COMPOSED_NAME, decimal("180"), ratio = 1.0)), stats.categories)
        assertEquals(listOf(CostLine(CostKind.Fee(COMPOSED_NAME), decimal("20"))), stats.costSegments)
    }

    /** 驗證上期虧損時以上期的絕對值為分母：轉虧為盈與虧損縮小是正數，虧損擴大是負數 */
    @Test
    fun calculate_上期虧損_成長率以上期絕對值為分母() {
        // Given
        val previous = makeOrder(
            id = "previous",
            date = Instant.parse("2026-10-20T00:00:00Z"),
            itemCost = decimal("100"),
        )
        val cases = listOf(
            Triple("50", "0", "1.5"),
            Triple("0", "50", "0.5"),
            Triple("0", "200", "-1"),
        )

        for ((chargedAmount, itemCost, expected) in cases) {
            // When
            val current = makeOrder(
                id = "current",
                chargedAmount = decimal(chargedAmount),
                itemCost = decimal(itemCost),
            )
            val stats = calculateStats(listOf(previous, current))

            // Then
            assertEquals(decimal(expected), stats.profitGrowth, "本期收款 $chargedAmount，成本 $itemCost")
        }
    }

    /** 驗證期間獲利是各段的精確合計，不經過浮點數 */
    @Test
    fun totalProfit_各段有十八位小數_精確加總() {
        // Given
        val orders = listOf(
            makeOrder(
                id = "october",
                date = Instant.parse("2026-10-20T00:00:00Z"),
                chargedAmount = decimal("100.123456789123456789"),
            ),
            makeOrder(id = "december", chargedAmount = decimal("200.987654321987654321")),
        )

        // When
        val stats = calculateStats(orders, range = InsightsDateRange.TWELVE_MONTHS)

        // Then
        assertEquals(decimal("301.11111111111111111"), stats.totalProfit)
    }

    /** 驗證合併結果又被合併時，類別只計最初的訂單，每張一次 */
    @Test
    fun calculate_連續合併_類別只計最初的訂單() {
        // Given
        val orders = listOf(
            makeOrder("A", status = OrderStatus.MERGED, chargedAmount = decimal("1000"), categories = listOf("Tea")),
            makeOrder("B", status = OrderStatus.MERGED, chargedAmount = decimal("2000"), categories = listOf("Cup")),
            makeOrder(
                id = "M1",
                status = OrderStatus.MERGED,
                chargedAmount = decimal("3000"),
                categories = listOf("Tea", "Cup"),
            ).copy(mergedSourceIds = listOf("A", "B")),
            makeOrder("C", status = OrderStatus.MERGED, chargedAmount = decimal("500"), categories = listOf("Tea")),
            makeOrder(id = "M2", chargedAmount = decimal("3500"), categories = listOf("Tea", "Cup"))
                .copy(mergedSourceIds = listOf("M1", "C")),
        )

        // When
        val stats = calculateStats(orders)

        // Then
        val expected = listOf(
            InsightsCategory("Cup", decimal("2000"), ratio = 1.0),
            InsightsCategory("Tea", decimal("1500"), ratio = 0.75),
        )
        assertEquals(expected, stats.categories)
    }

    /** 驗證第一名的獲利是 0 時，各類別的比例都是 0 */
    @Test
    fun calculate_第一名類別獲利為零_比例都是零() {
        // Given
        val orders = listOf("Cup", "Tea").map { makeOrder(id = it, categories = listOf(it)) }

        // When
        val stats = calculateStats(orders)

        // Then
        assertEquals(listOf("Cup", "Tea"), stats.categories.map(InsightsCategory::name))
        assertEquals(listOf(0.0, 0.0), stats.categories.map(InsightsCategory::ratio))
    }

    /**
     * 以 2026 年 12 月 3 日為目前時間計算統計
     *
     * @param orders 全部訂單
     * @param range 走勢圖與成長率的期間
     * @return 計算的結果，日期以 UTC 劃分，名稱依 `String.compareTo` 排序
     */
    private fun calculateStats(
        orders: List<LedgerOrder>,
        range: InsightsDateRange = InsightsDateRange.THIRTY_DAYS,
    ): InsightsStats = InsightsStats.calculate(
        orders = orders,
        range = range,
        now = Instant.parse("2026-12-03T12:00:00Z"),
        calendar = LedgerCalendar(TimeZone.UTC, firstWeekday = 1),
        collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) },
    )
}
