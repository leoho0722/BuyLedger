package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.domain.OrderSummary.CostKind
import com.leoho.buyledger.shared.domain.OrderSummary.CostLine
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.datetime.TimeZone

/** 分析統計比對名稱的單元測試；其他規則由 `insights-stats` 對照檔驗證 */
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
        val stats = InsightsStats.calculate(
            orders = orders,
            range = InsightsDateRange.THIRTY_DAYS,
            now = Instant.parse("2026-12-03T12:00:00Z"),
            calendar = LedgerCalendar(TimeZone.UTC, firstWeekday = 1),
            collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) },
        )

        // Then
        assertEquals(listOf(InsightsCategory(COMPOSED_NAME, decimal("180"), ratio = 1.0)), stats.categories)
        assertEquals(listOf(CostLine(CostKind.Fee(COMPOSED_NAME), decimal("20"))), stats.costSegments)
    }
}
