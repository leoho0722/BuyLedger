//
//  CampaignDetailSettlementSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import SwiftUI

/// 開團詳情的結算區段：收款金額、到貨進度、成本與損益
struct CampaignDetailSettlementSection: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 所有歸屬訂單的結算
    let settlement: CampaignSettlement

    // MARK: - Body

    /// 依序呈現收款、進度與損益的各列
    var body: some View {
        Section("campaigns.detail.label.campaignSettlement") {
            receivablesRow

            receivedRow

            outstandingRow

            receiptProgress

            arrivalProgress

            costRow

            profitRow

            marginRow
        }
        .labeledContentStyle(CampaignLabeledContentStyle(keepsValueOnOneLine: true))
    }
}

// MARK: - Private Views

private extension CampaignDetailSettlementSection {

    /// 應收金額，合併朗讀並提供 UI 測試讀取的金額
    var receivablesRow: some View {
        LabeledContent(
            "campaigns.detail.label.receivable",
            value: twdText(settlement.receivables)
        )
        .accessibilityElement(children: .combine)
        .accessibilityValue(twdText(settlement.receivables))
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailSummary(.receivables))
    }

    /// 已收金額，合併朗讀並提供 UI 測試讀取的金額
    var receivedRow: some View {
        LabeledContent(
            "orders.edit.label.paid",
            value: twdText(settlement.receivedAmount)
        )
        .accessibilityElement(children: .combine)
        .accessibilityValue(twdText(settlement.receivedAmount))
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailSummary(.received))
    }

    /// 尚未收款的金額
    var outstandingRow: some View {
        LabeledContent(
            "campaigns.detail.label.unpaid",
            value: twdText(settlement.outstandingAmount)
        )
    }

    /// 收款進度與整數百分比
    var receiptProgress: some View {
        CampaignProgressItem(
            title: "campaigns.detail.label.paymentProgress",
            trailingText: Decimal(settlement.receivedRatio).formatted(
                .percent.precision(.fractionLength(0)).locale(locale)
            ),
            value: settlement.receivedRatio,
            tint: .blGreen
        )
    }

    /// 已到貨筆數與未取消且未合併的訂單筆數
    var arrivalProgress: some View {
        CampaignProgressItem(
            title: "campaigns.detail.label.arrivalProgress",
            trailingText: settlement.arrivedCount.formatted(
                .progressCount(total: settlement.expectedArrivalCount)
            ),
            value: settlement.arrivalRatio
        )
    }

    /// 開團總成本
    var costRow: some View {
        LabeledContent(
            "orders.detail.label.totalCost",
            value: twdText(settlement.totalCost)
        )
    }

    /// 開團毛利
    var profitRow: some View {
        LabeledContent(
            "orders.detail.label.grossProfit",
            value: twdText(settlement.profit)
        )
    }

    /// 以實際收款為分母的利潤率
    var marginRow: some View {
        LabeledContent(
            "campaigns.detail.label.profitMargin",
            value: settlement.margin.formatted(
                .optionalPlaceholder(
                    Decimal.FormatStyle.Percent(locale: locale).precision(.fractionLength(1))
                )
            )
        )
    }
}

// MARK: - Private Method

private extension CampaignDetailSettlementSection {

    /// 新台幣金額文字；數值讀不懂時顯示「—」
    ///
    /// - Parameter amount: 金額
    /// - Returns: 依 App 語系格式化的文字
    func twdText(_ amount: Decimal?) -> String {
        amount.formatted(.optionalPlaceholder(.twd(locale: locale)))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("campaigns.detail.label.campaignSettlement") {
    List {
        CampaignDetailSettlementSection(settlement: CampaignDetailFigures.sample.settlement)
    }
}

#endif
