@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.domain.CampaignProfitRank
import com.leoho.buyledger.shared.domain.InsightsDateRange
import com.leoho.buyledger.shared.domain.InsightsHeatmap
import com.leoho.buyledger.shared.domain.InsightsStats
import kotlin.time.Instant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / Two campaigns with equal profit
// spectra-scenario: financial-formula-parity / The production ordering on iOS
/** 分析頁的走勢、類別、成本結構、熱力圖與開團排行 */
internal object InsightsStatsParity :
    ParitySubject<InsightsStatsParity.Input, InsightsStatsParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val orders = input.orders.map(ParityOrder::toLedgerOrder)
        val now = Instant.fromEpochMilliseconds(input.nowEpochMillis)
        val calendar = parityCalendar(input.timeZone, input.firstWeekday)
        val collator = parityNameCollator()
        val stats = InsightsStats.calculate(orders, input.range.dateRange, now, calendar, collator)
        val ranking = CampaignProfitRank.ranking(input.campaigns.map(ParityCampaign::toCampaign), orders, collator)
        return Expected(
            campaignRanking = ranking.map { CampaignRank(it.campaignName, it.id, it.profit, it.rank, it.ratio) },
            categories = stats.categories.map { Category(it.name, it.profit, it.ratio) },
            costSegments = stats.costSegments.map(::ParityCostLine),
            heatmap = Heatmap(InsightsHeatmap.calculate(orders, now, calendar)),
            totalCost = stats.totalCost,
            totalProfit = stats.totalProfit,
            trendBuckets = stats.trendBuckets.map { TrendBucket(it.label, it.profit) },
            trendRatio = stats.trendRatio,
        )
    }

    @Serializable
    class Input(
        val campaigns: List<ParityCampaign>,
        val firstWeekday: Int,
        val nowEpochMillis: Long,
        val orders: List<ParityOrder>,
        val range: Range,
        val timeZone: String,
    )

    @Serializable
    enum class Range(val dateRange: InsightsDateRange) {
        @SerialName("thirtyDays") THIRTY_DAYS(InsightsDateRange.THIRTY_DAYS),
        @SerialName("sixMonths") SIX_MONTHS(InsightsDateRange.SIX_MONTHS),
        @SerialName("twelveMonths") TWELVE_MONTHS(InsightsDateRange.TWELVE_MONTHS),
    }

    @Serializable
    class Expected(
        private val campaignRanking: List<CampaignRank>,
        private val categories: List<Category>,
        private val costSegments: List<ParityCostLine>,
        private val heatmap: Heatmap,
        private val totalCost: BigDecimal,
        private val totalProfit: BigDecimal,
        private val trendBuckets: List<TrendBucket>,
        private val trendRatio: BigDecimal?,
    )

    @Serializable
    class CampaignRank(
        private val campaignName: String,
        private val id: String,
        private val profit: BigDecimal,
        private val rank: Int,
        private val ratio: Double,
    )

    @Serializable
    class Category(private val name: String, private val profit: BigDecimal, private val ratio: Double)

    /** 格子依週次與星期排列 */
    @Serializable
    class Heatmap(private val cells: List<HeatmapCell>, private val maxCount: Int) {

        constructor(heatmap: InsightsHeatmap) : this(
            cells = heatmap.cells
                .map { (key, count) -> HeatmapCell(count = count, week = key.week, weekday = key.weekday) }
                .sortedWith(compareBy(HeatmapCell::week, HeatmapCell::weekday)),
            maxCount = heatmap.maxCount,
        )
    }

    @Serializable
    class HeatmapCell(private val count: Int, val week: Int, val weekday: Int)

    @Serializable
    class TrendBucket(private val label: String, private val profit: BigDecimal)
}
