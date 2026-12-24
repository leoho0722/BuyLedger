package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.compareCodePoints

/**
 * 開團毛利排行的一列
 *
 * @property id 開團的識別碼
 * @property rank 名次，從 1 開始
 * @property campaignName 開團名稱
 * @property profit 毛利
 * @property ratio 相對第一名的比例，0 到 1，只用於進度條長度
 */
public data class CampaignProfitRank(
    val id: String,
    val rank: Int,
    val campaignName: String,
    val profit: BigDecimal,
    val ratio: Double,
) {

    /** 建立開團毛利排行 */
    public companion object {

        /**
         * 依毛利由高到低排列有訂單的開團
         *
         * 毛利相同時依名稱，再依識別碼；訂單歸屬照 [CampaignSummary.batch]，合併產生的訂單不計入，其餘不分狀態都計入
         *
         * @param campaigns 要排名的開團
         * @param orders 全部訂單
         * @param collator 開團名稱的排序規則
         * @return 依名次排列的清單，沒有訂單的開團不列出
         */
        public fun ranking(
            campaigns: List<Campaign>,
            orders: List<LedgerOrder>,
            collator: NameCollator,
        ): List<CampaignProfitRank> {
            val summaries = CampaignSummary.batch(campaigns.map(Campaign::name), orders, collator)
            val ranked = campaigns
                .map { it to summaries.getValue(it.name) }
                .filter { (_, summary) -> summary.orderCount > 0 }
                .map { (campaign, summary) -> campaign to summary.profit }
                .sortedWith(
                    compareByDescending<Pair<Campaign, BigDecimal>> { (_, profit) -> profit }
                        .thenBy(LookupNameOrdering(collator)) { (campaign, _) -> campaign.name }
                        .thenBy(::compareCodePoints) { (campaign, _) -> campaign.id },
                )
            val topProfit = ranked.firstOrNull()?.second ?: BigDecimal.ZERO
            return ranked.mapIndexed { index, (campaign, profit) ->
                CampaignProfitRank(
                    id = campaign.id,
                    rank = index + 1,
                    campaignName = campaign.name,
                    profit = profit,
                    ratio = displayRatioToTop(profit, topProfit),
                )
            }
        }
    }
}
