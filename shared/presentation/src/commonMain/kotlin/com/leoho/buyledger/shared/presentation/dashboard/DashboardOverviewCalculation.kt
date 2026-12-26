package com.leoho.buyledger.shared.presentation.dashboard

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.domain.CampaignSummary
import com.leoho.buyledger.shared.domain.DashboardStats
import com.leoho.buyledger.shared.domain.itemSummary
import com.leoho.buyledger.shared.domain.summary
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.toCanonicalText

/**
 * 計算總覽頁顯示的統計，在計算用的派送器執行
 *
 * @param orders 全部訂單
 * @param campaigns 全部開團，依開團清單的順序
 * @param monthlyGoalTwd 月目標的正規化十進位字串，`0` 代表未設定
 * @param moment 這次計算採用的時間與曆法
 * @param nameCollator 名稱的排序規則
 * @return 畫面要顯示的統計
 * @throws IllegalStateException 月目標讀不懂，或金額的整數部分超過 38 位時
 */
internal fun calculateOverview(
    orders: List<LedgerOrder>,
    campaigns: List<Campaign>,
    monthlyGoalTwd: String,
    moment: LedgerMoment,
    nameCollator: NameCollator,
): DashboardContent.Overview {
    val monthlyGoal = checkNotNull(CanonicalDecimal.parse(monthlyGoalTwd)) { "月目標不是十進位數字" }
    val stats = DashboardStats.calculate(orders, monthlyGoal, moment.now, moment.calendar)
    return DashboardContent.Overview(
        calculatedAtEpochMillis = moment.now.toEpochMilliseconds(),
        timeZoneId = moment.calendarSettings.timeZoneId,
        month = stats.toMonth(),
        activeOrderCount = stats.activeCount,
        goal = stats.toGoal(),
        profitTrend = stats.sparkline,
        ongoingCampaigns = ongoingCampaigns(campaigns, orders, nameCollator),
        recentOrders = stats.recentOrders.map { it.toRecentItem() },
    )
}

/** 是否仍在收單，總覽只列出這些開團 */
private val Campaign.isOngoing: Boolean
    get() = status == CampaignStatus.ONGOING

/**
 * 彙總進行中的開團
 *
 * @param campaigns 全部開團
 * @param orders 全部訂單
 * @param nameCollator 名稱的排序規則
 * @return 每個進行中的開團一列，沒有訂單的也列出，順序和 [campaigns] 相同
 */
private fun ongoingCampaigns(
    campaigns: List<Campaign>,
    orders: List<LedgerOrder>,
    nameCollator: NameCollator,
): List<OngoingCampaignItem> {
    val ongoing = campaigns.filter { it.isOngoing }
    val summaries = CampaignSummary.batch(ongoing.map(Campaign::name), orders, nameCollator)
    return ongoing.map { it.toItem(summaries.getValue(it.name)) }
}

/**
 * 取出本月的金額與筆數
 *
 * @return 金額與比例是正規化字串的 [DashboardMonth]
 */
private fun DashboardStats.toMonth(): DashboardMonth = DashboardMonth(
    revenue = revenue.toCanonicalText(),
    cost = cost.toCanonicalText(),
    profit = profit.toCanonicalText(),
    margin = margin.toCanonicalText(),
    orderCount = orderCount,
    revenueChange = revenueDelta?.toCanonicalText(),
    costChange = costDelta?.toCanonicalText(),
    profitChange = profitDelta?.toCanonicalText(),
    marginChange = marginDelta?.toCanonicalText(),
)

/**
 * 取出月目標與進度
 *
 * @return 目標大於 0 時的進度，否則為 `null`
 */
private fun DashboardStats.toGoal(): DashboardGoal? =
    if (goal > BigDecimal.ZERO) DashboardGoal(goal.toCanonicalText(), goalProgress, goalPercent) else null

/**
 * 轉成進行中開團的一列
 *
 * @param summary 這個開團的訂單彙總
 * @return 金額是正規化字串的 [OngoingCampaignItem]
 */
private fun Campaign.toItem(summary: CampaignSummary): OngoingCampaignItem = OngoingCampaignItem(
    id = id,
    name = name,
    orderCount = summary.orderCount,
    receivables = summary.receivables.toCanonicalText(),
    receivedAmount = summary.receivedAmount.toCanonicalText(),
    receivedRatio = summary.receivedRatio,
    arrivedCount = summary.arrivedCount,
    activeCount = summary.activeCount,
    deliveryRatio = summary.deliveryRatio,
)

/**
 * 轉成最近訂單的一列
 *
 * @return 金額是正規化字串、日期是毫秒的 [RecentOrderItem]
 */
private fun LedgerOrder.toRecentItem(): RecentOrderItem {
    val amounts = summary
    return RecentOrderItem(
        id = id,
        customerName = customer.name,
        customerInitials = customer.initials,
        status = status,
        orderedAtEpochMillis = date.toEpochMilliseconds(),
        itemSummary = itemSummary,
        categories = categories,
        revenue = amounts.revenue.toCanonicalText(),
        profit = amounts.profit.toCanonicalText(),
    )
}
