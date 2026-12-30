package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.domain.CampaignSummary
import com.leoho.buyledger.shared.domain.isSettled
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.toCanonicalText
import kotlinx.datetime.LocalDate

/**
 * 依狀態篩選與分組算出清單內容
 *
 * @param ledger 全部開團與訂單
 * @param statusFilter 只顯示這個狀態的開團；`null` 時全部顯示
 * @param grouping 分組的單位
 * @param moment 計算當時的時間與曆法
 * @param collator 名稱的排序規則
 * @return 清單內容
 */
internal fun calculateCampaignList(
    ledger: CampaignLedger,
    statusFilter: CampaignStatus?,
    grouping: CampaignGrouping,
    moment: LedgerMoment,
    collator: NameCollator,
): CampaignListContent.Loaded {
    val visible = ledger.campaigns.filter { statusFilter == null || it.status == statusFilter }
    val summaries = ledger.summaries(visible, collator)
    val calendar = moment.calendar
    val names = LookupNameOrdering(collator)
    val order = compareByDescending<Campaign> { it.openDate }.thenBy(names) { it.name }
    val sections = visible
        .groupBy { bucket(calendar.localDate(it.openDate), grouping) }
        .entries
        .sortedByDescending { it.key }
        .map { (date, members) ->
            val sorted = members.sortedWith(order)
            CampaignSection(
                title = title(sectionKind(grouping), date, calendar),
                subgroups = subgroups(sorted, grouping, calendar).map { (subtitle, campaigns) ->
                    CampaignSubgroup(subtitle, campaigns.map { item(it, summaries[it.id]) })
                },
            )
        }
    return CampaignListContent.Loaded(
        referenceEpochMillis = moment.now.toEpochMilliseconds(),
        timeZoneId = moment.calendarSettings.timeZoneId,
        hasCampaigns = ledger.campaigns.isNotEmpty(),
        isOrderReadFailed = ledger.isOrderReadFailed,
        sections = sections,
    )
}

/**
 * 開團日期屬於哪一個區段
 *
 * @param date 開團日期
 * @param grouping 分組的單位
 * @return 區段的第一天
 */
private fun bucket(date: LocalDate, grouping: CampaignGrouping): LocalDate = when (grouping) {
    CampaignGrouping.DAY -> date
    CampaignGrouping.MONTH -> LocalDate(date.year, date.month, 1)
    CampaignGrouping.YEAR -> LocalDate(date.year, 1, 1)
}

/**
 * 區段標題的格式
 *
 * @param grouping 分組的單位
 * @return 和分組單位對應的格式
 */
private fun sectionKind(grouping: CampaignGrouping): CampaignSectionTitleKind = when (grouping) {
    CampaignGrouping.DAY -> CampaignSectionTitleKind.DAY
    CampaignGrouping.MONTH -> CampaignSectionTitleKind.YEAR_MONTH
    CampaignGrouping.YEAR -> CampaignSectionTitleKind.YEAR
}

/**
 * 建立標題
 *
 * @param kind 日期格式
 * @param date 標題代表的第一天
 * @param calendar 換算零點用的日曆
 * @return 標題
 */
private fun title(
    kind: CampaignSectionTitleKind,
    date: LocalDate,
    calendar: LedgerCalendar,
): CampaignSectionTitle = CampaignSectionTitle(kind, calendar.startOfDay(date).toEpochMilliseconds())

/**
 * 區段內的子群組
 *
 * @param campaigns 區段內已排序的開團
 * @param grouping 分組的單位
 * @param calendar 決定開團在哪一天的日曆
 * @return 依日分組時整個區段是一個沒有標題的子群組；依月分日、依年分月，由新到舊
 */
private fun subgroups(
    campaigns: List<Campaign>,
    grouping: CampaignGrouping,
    calendar: LedgerCalendar,
): List<Pair<CampaignSectionTitle?, List<Campaign>>> {
    val (unit, kind) = when (grouping) {
        CampaignGrouping.DAY -> return listOf(null to campaigns)
        CampaignGrouping.MONTH -> CampaignGrouping.DAY to CampaignSectionTitleKind.DAY
        CampaignGrouping.YEAR -> CampaignGrouping.MONTH to CampaignSectionTitleKind.MONTH
    }
    return campaigns
        .groupBy { bucket(calendar.localDate(it.openDate), unit) }
        .entries
        .sortedByDescending { it.key }
        .map { (date, members) -> title(kind, date, calendar) to members }
}

/**
 * 清單上的一列
 *
 * @param campaign 開團
 * @param summary 它的訂單彙總；沒有可用的訂單時為 `null`
 * @return 列的內容
 */
private fun item(campaign: Campaign, summary: CampaignSummary?): CampaignListItem = CampaignListItem(
    id = campaign.id,
    name = campaign.name,
    status = campaign.status,
    isSettled = campaign.isSettled,
    openDateEpochMillis = campaign.openDate.toEpochMilliseconds(),
    figures = summary?.let(::figures),
)

/**
 * 清單列的訂單彙總
 *
 * @param summary 開團的訂單彙總
 * @return 畫面使用的內容
 */
private fun figures(summary: CampaignSummary): CampaignListFigures = CampaignListFigures(
    orderCount = summary.orderCount,
    receivables = summary.receivables.toCanonicalText(),
    receivedAmount = summary.receivedAmount.toCanonicalText(),
    receivedRatio = summary.receivedRatio,
    arrivedCount = summary.arrivedCount,
    expectedArrivalCount = summary.expectedArrivalCount,
    arrivalRatio = summary.arrivalRatio,
)
