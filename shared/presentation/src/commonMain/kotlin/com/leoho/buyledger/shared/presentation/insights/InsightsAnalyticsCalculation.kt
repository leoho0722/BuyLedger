package com.leoho.buyledger.shared.presentation.insights

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.domain.CampaignProfitRank
import com.leoho.buyledger.shared.domain.InsightsCategory
import com.leoho.buyledger.shared.domain.InsightsDateRange
import com.leoho.buyledger.shared.domain.InsightsHeatmap
import com.leoho.buyledger.shared.domain.InsightsStats
import com.leoho.buyledger.shared.domain.OrderSummary.CostKind
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.toCanonicalText

/**
 * 計算分析頁顯示的統計，在計算用的派送器執行
 *
 * @param orders 全部訂單
 * @param campaigns 全部開團
 * @param range 趨勢期間
 * @param moment 這次計算採用的時間與曆法
 * @param nameCollator 名稱的排序規則
 * @return 畫面要顯示的統計
 * @throws IllegalStateException 金額的整數部分超過 38 位時
 */
internal fun calculateAnalytics(
    orders: List<LedgerOrder>,
    campaigns: List<Campaign>,
    range: InsightsRange,
    moment: LedgerMoment,
    nameCollator: NameCollator,
): InsightsContent.Analytics {
    val stats = InsightsStats.calculate(orders, range.dateRange, moment.now, moment.calendar, nameCollator)
    return InsightsContent.Analytics(
        range = range,
        trend = stats.trendBuckets.map { InsightsTrendItem(it.label, it.profit.toCanonicalText()) },
        totalProfit = stats.totalProfit.toCanonicalText(),
        profitChange = stats.profitGrowth?.toCanonicalText(),
        categories = stats.categories.map { it.toItem() },
        costSegments = stats.costSegments.map { InsightsCostItem(it.kind.toItemKind(), it.amount.toCanonicalText()) },
        totalCost = stats.totalCost.toCanonicalText(),
        campaignRanks = CampaignProfitRank.ranking(campaigns, orders, nameCollator).map { it.toItem() },
        heatmap = InsightsHeatmap.calculate(orders, moment.now, moment.calendar).toItem(),
    )
}

/** 公式使用的期間 */
private val InsightsRange.dateRange: InsightsDateRange
    get() = when (this) {
        InsightsRange.THIRTY_DAYS -> InsightsDateRange.THIRTY_DAYS
        InsightsRange.SIX_MONTHS -> InsightsDateRange.SIX_MONTHS
        InsightsRange.TWELVE_MONTHS -> InsightsDateRange.TWELVE_MONTHS
    }

/**
 * 轉成類別獲利排行的一列
 *
 * @return 金額是正規化字串的 [InsightsCategoryItem]
 */
private fun InsightsCategory.toItem(): InsightsCategoryItem =
    InsightsCategoryItem(name = name, profit = profit.toCanonicalText(), ratio = ratio)

/**
 * 轉成畫面使用的成本種類
 *
 * @return 對應的 [InsightsCostKind]
 */
private fun CostKind.toItemKind(): InsightsCostKind = when (this) {
    CostKind.ItemCost -> InsightsCostKind.ItemCost
    CostKind.DomesticShipping -> InsightsCostKind.DomesticShipping
    CostKind.InternationalShipping -> InsightsCostKind.InternationalShipping
    CostKind.ForeignDomesticShipping -> InsightsCostKind.ForeignDomesticShipping
    is CostKind.Fee -> InsightsCostKind.Fee(name)
}

/**
 * 轉成開團毛利排行的一列
 *
 * @return 金額是正規化字串的 [InsightsCampaignRankItem]
 */
private fun CampaignProfitRank.toItem(): InsightsCampaignRankItem = InsightsCampaignRankItem(
    id = id,
    rank = rank,
    campaignName = campaignName,
    profit = profit.toCanonicalText(),
    ratio = ratio,
)

/**
 * 轉成依週次與星期排列的清單
 *
 * @return 只含有訂單的格子的 [InsightsOrderHeatmap]
 */
private fun InsightsHeatmap.toItem(): InsightsOrderHeatmap = InsightsOrderHeatmap(
    cells = cells
        .map { (key, orderCount) -> InsightsHeatmapCell(key.week, key.weekday, orderCount) }
        .sortedWith(compareBy(InsightsHeatmapCell::week, InsightsHeatmapCell::weekday)),
    maxCount = maxCount,
)
