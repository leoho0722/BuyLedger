package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.OrderSummary.CostKind
import com.leoho.buyledger.shared.domain.OrderSummary.CostLine
import kotlinx.datetime.DateTimeUnit
import kotlinx.datetime.YearMonth
import kotlinx.datetime.minus
import kotlinx.datetime.number
import kotlinx.datetime.yearMonth
import kotlin.time.Instant

/**
 * 分析頁的統計
 *
 * @property trendBuckets 走勢圖的每一段，由舊到新
 * @property profitGrowth 期間獲利相對上一個等長期間的成長率；上一個期間的獲利合計為 0 時為 `null`
 * @property categories 類別的獲利排行，獲利相同時依名稱
 * @property costSegments 全部期間的成本結構，只列出大於 0 的項目
 * @property totalCost 全部期間的總成本
 */
public data class InsightsStats(
    val trendBuckets: List<InsightsTrendBucket>,
    val profitGrowth: BigDecimal?,
    val categories: List<InsightsCategory>,
    val costSegments: List<CostLine>,
    val totalCost: BigDecimal,
) {

    /** 期間內的淨獲利 */
    val totalProfit: BigDecimal = trendBuckets.total(InsightsTrendBucket::profit)

    /** 分析頁統計的計算 */
    public companion object {

        /**
         * 計算分析頁的統計
         *
         * @param orders 全部訂單；走勢、成長率與成本只計 [revenueAttributionOrders]，類別只計 [isCountedInCategoryBreakdown]
         * @param range 走勢圖與成長率的期間，不影響類別排行與成本結構
         * @param now 目前時間，決定期間的終點
         * @param calendar 劃分日期與月份的時區
         * @param collator 類別與費用的名稱排序
         * @return 走勢、成長率、類別排行與成本結構
         */
        public fun calculate(
            orders: List<LedgerOrder>,
            range: InsightsDateRange,
            now: Instant,
            calendar: LedgerCalendar,
            collator: NameCollator,
        ): InsightsStats {
            val nameOrdering = LookupNameOrdering(collator)
            val attributedOrders = orders.revenueAttributionOrders().map { DatedSummary(it.date, it.summary) }
            val summaries = attributedOrders.map(DatedSummary::summary)
            val trendBuckets = trendBuckets(attributedOrders, range, now, calendar)
            return InsightsStats(
                trendBuckets = trendBuckets,
                profitGrowth = growth(
                    current = trendBuckets.total(InsightsTrendBucket::profit),
                    previous = previousPeriodProfit(attributedOrders, range, now, calendar),
                ),
                categories = categories(orders, nameOrdering),
                costSegments = costSegments(summaries, nameOrdering),
                totalCost = summaries.total(OrderSummary::totalCost),
            )
        }

        /**
         * 把趨勢期間切成走勢圖的各段並加總獲利，30 天逐日、其他逐月
         *
         * @param orders 計入營收的訂單
         * @param range 趨勢期間
         * @param now 目前時間，所在的日或月是最後一段
         * @param calendar 劃分日期與月份的時區
         * @return 由舊到新的各段，沒有訂單的段獲利為 0
         */
        private fun trendBuckets(
            orders: List<DatedSummary>,
            range: InsightsDateRange,
            now: Instant,
            calendar: LedgerCalendar,
        ): List<InsightsTrendBucket> {
            val today = calendar.localDate(now)
            val offsets = (0 until range.length).reversed()
            return when (range) {
                InsightsDateRange.THIRTY_DAYS -> {
                    val profits = orders.profitBy { calendar.localDate(it) }
                    offsets.map { offset ->
                        val date = today.minus(offset, DateTimeUnit.DAY)
                        val label = "${twoDigits(date.month.number)}/${twoDigits(date.day)}"
                        InsightsTrendBucket(label, profits[date] ?: BigDecimal.ZERO)
                    }
                }

                InsightsDateRange.SIX_MONTHS, InsightsDateRange.TWELVE_MONTHS -> {
                    val profits = orders.profitBy { calendar.localDate(it).yearMonth }
                    offsets.map { offset ->
                        val month = today.yearMonth.minus(offset, DateTimeUnit.MONTH)
                        InsightsTrendBucket(label(month, range), profits[month] ?: BigDecimal.ZERO)
                    }
                }
            }
        }

        /**
         * 逐月走勢圖的標籤
         *
         * @param month 這一段的月份
         * @param range 趨勢期間；6 個月用完整年份，12 個月只取後兩位
         * @return `yyyy/MM` 或 `yy/MM`
         */
        private fun label(month: YearMonth, range: InsightsDateRange): String {
            val year = if (range == InsightsDateRange.SIX_MONTHS) "${month.year}" else twoDigits(month.year % 100)
            return "$year/${twoDigits(month.month.number)}"
        }

        /**
         * 不足兩位的數字前面補 0
         *
         * @param number 日、月份或年份的後兩位
         * @return 至少兩個字元的字串
         */
        private fun twoDigits(number: Int): String = number.toString().padStart(2, '0')

        /**
         * 上一個等長期間的淨獲利
         *
         * 期間以當地的同一時刻為界，不是整天；含起點、不含終點
         *
         * @param orders 計入營收的訂單
         * @param range 趨勢期間
         * @param now 目前時間，往前一個期間長度是上一期的終點
         * @param calendar 劃分期間的時區
         * @return 淨獲利合計；期間內沒有訂單時為 0
         */
        private fun previousPeriodProfit(
            orders: List<DatedSummary>,
            range: InsightsDateRange,
            now: Instant,
            calendar: LedgerCalendar,
        ): BigDecimal {
            val end = calendar.adding(-range.length, range.unit, now)
            val start = calendar.adding(-range.length, range.unit, end)
            return orders.filter { it.date in start..<end }.total { it.summary.profit }
        }

        /**
         * 依類別加總獲利並排行
         *
         * 只計 [isCountedInCategoryBreakdown] 的訂單。一張訂單有多個類別時，每個類別都計入整張訂單的獲利
         *
         * @param orders 全部訂單
         * @param nameOrdering 獲利相同時的類別名稱排序
         * @return 獲利由高到低的類別，不含空白名稱
         */
        private fun categories(orders: List<LedgerOrder>, nameOrdering: LookupNameOrdering): List<InsightsCategory> {
            val totals = orders
                .filter { it.isCountedInCategoryBreakdown }
                .flatMap { order ->
                    val profit = order.summary.profit
                    order.categories.map { NamedAmount(it.trimmedWhitespace(), profit) }
                }.filter { it.name.isNotEmpty() }
                .totalByName()
                .sortedWith(compareByDescending(NamedAmount::amount).thenBy(nameOrdering, NamedAmount::name))
            val topProfit = totals.firstOrNull()?.amount ?: BigDecimal.ZERO
            return totals.map { InsightsCategory(it.name, it.amount, displayRatioToTop(it.amount, topProfit)) }
        }

        /**
         * 加總成本結構，固定的四項在前，費用依名稱加總並排序
         *
         * @param summaries 計入營收的各訂單收款、成本與獲利
         * @param nameOrdering 費用名稱的排序
         * @return 金額大於 0 的項目
         */
        private fun costSegments(summaries: List<OrderSummary>, nameOrdering: LookupNameOrdering): List<CostLine> {
            val fixedLines = listOf(
                CostLine(CostKind.ItemCost, summaries.total(OrderSummary::itemCost)),
                CostLine(CostKind.DomesticShipping, summaries.total(OrderSummary::domesticShipping)),
                CostLine(CostKind.InternationalShipping, summaries.total(OrderSummary::internationalShipping)),
                CostLine(CostKind.ForeignDomesticShipping, summaries.total(OrderSummary::foreignDomesticShipping)),
            )
            val feeLines = summaries
                .flatMap { summary -> summary.feeLines.map { NamedAmount(it.name, it.amount) } }
                .totalByName()
                .sortedWith(compareBy(nameOrdering, NamedAmount::name))
                .map { CostLine(CostKind.Fee(it.name), it.amount) }
            return (fixedLines + feeLines).filter { it.amount > BigDecimal.ZERO }
        }

        /**
         * 依訂單日期所屬的期間加總獲利
         *
         * @param K 期間的型別
         * @param period 由訂單日期得出所屬的期間
         * @return 各期間的獲利合計，沒有訂單的期間不在裡面
         */
        private fun <K> List<DatedSummary>.profitBy(period: (Instant) -> K): Map<K, BigDecimal> =
            groupBy { period(it.date) }.mapValues { (_, orders) -> orders.total { it.summary.profit } }
    }

    /**
     * 訂單日期與它的收款、成本與獲利
     *
     * @property date 訂單日期
     * @property summary 收款、成本與獲利
     */
    private class DatedSummary(val date: Instant, val summary: OrderSummary)
}

/**
 * 走勢圖的一段
 *
 * @property label 期間的標籤，30 天是 `MM/dd`，6 個月是 `yyyy/MM`，12 個月是 `yy/MM`
 * @property profit 淨獲利
 */
public data class InsightsTrendBucket(val label: String, val profit: BigDecimal)

/**
 * 類別獲利排行的一列
 *
 * @property name 類別名稱，不含頭尾空白
 * @property profit 累計獲利
 * @property ratio 相對第一名的比例，0 到 1，只用於進度條長度
 */
public data class InsightsCategory(
    val name: String,
    val profit: BigDecimal,
    val ratio: Double,
)
