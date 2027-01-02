package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.domain.CampaignDistributionRow
import com.leoho.buyledger.shared.domain.CampaignSummary
import com.leoho.buyledger.shared.domain.displayId
import com.leoho.buyledger.shared.domain.isSettled
import com.leoho.buyledger.shared.domain.itemSummary
import com.leoho.buyledger.shared.presentation.statistics.toCanonicalText

/**
 * 算出開團詳情的內容
 *
 * @param campaign 要顯示的開團
 * @param ledger 提供訂單彙總的帳本
 * @param link 開團的提醒；沒有時為 `null`
 * @param isShowingUnpaidOnly 分貨清單是否只顯示還沒全部收款的客戶
 * @param collator 客戶名稱的排序規則
 * @return 詳情內容
 */
internal fun calculateCampaignDetail(
    campaign: Campaign,
    ledger: CampaignLedger,
    link: CampaignReminderLink?,
    isShowingUnpaidOnly: Boolean,
    collator: NameCollator,
): CampaignDetailContent.Loaded = CampaignDetailContent.Loaded(
    name = campaign.name,
    status = campaign.status,
    isSettled = campaign.isSettled,
    openDateEpochMillis = campaign.openDate.toEpochMilliseconds(),
    closeDateEpochMillis = campaign.closeDate?.toEpochMilliseconds(),
    settledDateEpochMillis = campaign.settledDate?.toEpochMilliseconds(),
    notes = campaign.notes,
    reminderEpochMillis = link?.reminderTimestamp?.toEpochMilliseconds(),
    isOrderReadFailed = ledger.isOrderReadFailed,
    figures = ledger.summary(campaign.id, collator)?.let { figures(it, isShowingUnpaidOnly) },
)

/**
 * 結算與分貨
 *
 * @param summary 開團的訂單彙總
 * @param isShowingUnpaidOnly 分貨清單是否只顯示還沒全部收款的客戶
 * @return 畫面使用的內容
 */
private fun figures(summary: CampaignSummary, isShowingUnpaidOnly: Boolean): CampaignDetailFigures {
    val rows = if (isShowingUnpaidOnly) summary.unpaidDistribution else summary.distribution
    return CampaignDetailFigures(
        settlement = CampaignSettlement(
            receivables = summary.receivables.toCanonicalText(),
            receivedAmount = summary.receivedAmount.toCanonicalText(),
            outstandingAmount = summary.outstandingAmount.toCanonicalText(),
            receivedRatio = summary.receivedRatio,
            totalCost = summary.totalCost.toCanonicalText(),
            profit = summary.profit.toCanonicalText(),
            margin = summary.margin.toCanonicalText(),
            arrivedCount = summary.arrivedCount,
            expectedArrivalCount = summary.expectedArrivalCount,
            arrivalRatio = summary.arrivalRatio,
        ),
        distribution = rows.map(::distributionItem),
    )
}

/**
 * 分貨清單的一位客戶
 *
 * @param row 客戶的分貨
 * @return 畫面使用的內容
 */
private fun distributionItem(row: CampaignDistributionRow): CampaignDistributionItem = CampaignDistributionItem(
    customerName = row.customerName,
    totalQuantity = row.totalQuantity,
    totalAmount = row.totalAmount.toCanonicalText(),
    isFullyReceived = row.isFullyReceived,
    orders = row.orders.map {
        CampaignOrderItem(
            orderId = it.id,
            displayId = it.displayId,
            itemSummary = it.itemSummary,
            chargedAmount = it.chargedAmount.toCanonicalText(),
            receiptStatus = it.paymentReceiptStatus,
        )
    },
)
