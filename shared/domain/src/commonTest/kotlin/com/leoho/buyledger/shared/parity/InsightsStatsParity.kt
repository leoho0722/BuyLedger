@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.domain.CampaignProfitRank
import com.leoho.buyledger.shared.domain.InsightsDateRange
import com.leoho.buyledger.shared.domain.InsightsHeatmap
import com.leoho.buyledger.shared.domain.InsightsStats
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlin.time.Instant

// spectra-scenario: financial-formula-parity / Two campaigns with equal profit
// spectra-scenario: financial-formula-parity / The production ordering on iOS
/** 分析頁的走勢、類別、成本結構、熱力圖與開團排行 */
internal object InsightsStatsParity :
    ParitySubject<InsightsStatsParity.Input, InsightsStatsParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 算出分析頁的統計與開團毛利排行
     *
     * @param input 案例的輸入
     * @return 統計與開團排行，欄位見 [Expected]
     */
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
            trendRatio = stats.profitGrowth,
        )
    }

    /**
     * 分析頁統計的輸入
     *
     * @property campaigns 要排名的開團
     * @property firstWeekday 一週的第一天，1 是週日，2 是週一；統計計算不讀取，只傳給 `LedgerCalendar`
     * @property nowEpochMillis 目前時間，Unix 紀元起算的毫秒數，決定期間的終點
     * @property orders 全部訂單
     * @property range 趨勢期間，決定走勢圖、成長率與期間內的淨獲利；其他統計不受影響
     * @property timeZone 時區名稱，例如 `Asia/Taipei`，用來劃分日期與月份
     */
    @Serializable
    class Input(
        val campaigns: List<ParityCampaign>,
        val firstWeekday: Int,
        val nowEpochMillis: Long,
        val orders: List<ParityOrder>,
        val range: Range,
        val timeZone: String,
    )

    /**
     * 趨勢期間在對照檔的形式
     *
     * @property dateRange 對應的 [InsightsDateRange]
     */
    @Serializable
    enum class Range(val dateRange: InsightsDateRange) {

        /** 過去 30 天，逐日 */
        @SerialName("thirtyDays")
        THIRTY_DAYS(InsightsDateRange.THIRTY_DAYS),

        /** 過去 6 個月，逐月 */
        @SerialName("sixMonths")
        SIX_MONTHS(InsightsDateRange.SIX_MONTHS),

        /** 過去 12 個月，逐月 */
        @SerialName("twelveMonths")
        TWELVE_MONTHS(InsightsDateRange.TWELVE_MONTHS),
    }

    /**
     * 分析頁統計的計算結果
     *
     * @property campaignRanking 開團毛利排行，沒有訂單的開團不列出
     * @property categories 類別獲利排行
     * @property costSegments 全部期間的成本結構，只列出金額大於 0 的項目
     * @property heatmap 近 8 週每天的下單熱力圖
     * @property totalCost 全部期間的總成本
     * @property totalProfit 期間內的淨獲利
     * @property trendBuckets 走勢圖的各段，由舊到新
     * @property trendRatio 期間獲利相對上一個等長期間的成長率；上一個期間的獲利合計為 0 時為 `null`
     */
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

    /**
     * 開團毛利排行的一列在對照檔的形式，欄位意義見 [CampaignProfitRank]
     *
     * @property campaignName 開團名稱
     * @property id 開團的識別碼
     * @property profit 毛利
     * @property rank 名次，從 1 開始
     * @property ratio 相對第一名的比例，0 到 1，只用於進度條長度
     */
    @Serializable
    class CampaignRank(
        private val campaignName: String,
        private val id: String,
        private val profit: BigDecimal,
        private val rank: Int,
        private val ratio: Double,
    )

    /**
     * 類別獲利排行的一列在對照檔的形式，欄位意義見 `InsightsCategory`
     *
     * @property name 類別名稱，不含頭尾空白
     * @property profit 累計獲利
     * @property ratio 相對第一名的比例，0 到 1，只用於進度條長度
     */
    @Serializable
    class Category(
        private val name: String,
        private val profit: BigDecimal,
        private val ratio: Double,
    )

    /**
     * 熱力圖在對照檔的形式，欄位意義見 [InsightsHeatmap]
     *
     * @property cells 有訂單的格子
     * @property maxCount 單日最高筆數；近 8 週內沒有訂單時為 1
     */
    @Serializable
    class Heatmap(private val cells: List<HeatmapCell>, private val maxCount: Int) {

        /**
         * 由 [InsightsHeatmap] 建立，格子依週次與星期排序
         *
         * @param heatmap 要轉換的熱力圖
         */
        constructor(heatmap: InsightsHeatmap) : this(
            cells = heatmap.cells
                .map { (key, count) -> HeatmapCell(count = count, week = key.week, weekday = key.weekday) }
                .sortedWith(compareBy(HeatmapCell::week, HeatmapCell::weekday)),
            maxCount = heatmap.maxCount,
        )
    }

    /**
     * 熱力圖的一格與筆數，週次與星期的意義見 [InsightsHeatmap.Key]
     *
     * @property count 這一格的下單筆數
     * @property week 第幾週，0 是最早的一週，7 是本週
     * @property weekday 星期幾，0 是週一，6 是週日
     */
    @Serializable
    class HeatmapCell(
        private val count: Int,
        val week: Int,
        val weekday: Int,
    )

    /**
     * 走勢圖的一段在對照檔的形式，欄位意義見 `InsightsTrendBucket`
     *
     * @property label 期間的標籤，30 天是 `MM/dd`，6 個月是 `yyyy/MM`，12 個月是 `yy/MM`
     * @property profit 淨獲利
     */
    @Serializable
    class TrendBucket(private val label: String, private val profit: BigDecimal)
}
