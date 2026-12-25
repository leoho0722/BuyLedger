//
//  InsightsCampaignProfitCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 分析頁的每團毛利排行卡，點擊一列會通知呼叫端查看該開團
struct InsightsCampaignProfitCard: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時開團名稱與金額上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 點擊排行列的動作，帶開團名稱
    let onCampaignTapped: (String) -> Void

    /// 依毛利由高到低排列的開團排行
    let ranks: [CampaignProfitRank]

    // MARK: - Body

    /// 卡片骨架，由上而下是標題與每個開團一列的毛利進度
    var body: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                title

                rankRows
            }
        }
    }
}

// MARK: - Private Views

private extension InsightsCampaignProfitCard {

    /// 固定顯示「每團毛利排行」的卡片標題
    var title: some View {
        Text("insights.chart.label.campaignProfitRanking")
            .font(LKFont.label)
            .foregroundStyle(LKColor.textPrimary)
    }

    /// 每個開團一列可點擊的毛利進度
    var rankRows: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            ForEach(ranks) {
                rankRow($0)
            }
        }
    }

    /// 組出單一開團的可點擊排行列
    ///
    /// - Parameter rank: 開團的毛利排行資料
    /// - Returns: 排行列
    func rankRow(_ rank: CampaignProfitRank) -> some View {
        Button {
            onCampaignTapped(rank.campaignName)
        } label: {
            rankRowContent(rank)
                .frame(minHeight: LKSize.tapMinIos)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(
            Text(
                LocalizedStringResource(
                    "insights.chart.accessibility.viewDetails",
                    defaultValue: "\(rank.campaignName)"
                )
            )
        )
        .accessibilityValue(Text(verbatim: profitText(rank.profit)))
        .accessibilityIdentifier(BLAccessibilityID.Insights.campaignRankRow(campaignID: rank.id))
    }

    /// 組出排行列的內容，上方是名次、開團名稱與毛利，下方是相對於第一名的進度條
    ///
    /// - Parameter rank: 開團的毛利排行資料
    /// - Returns: 合併成一個朗讀單位的列內容
    func rankRowContent(_ rank: CampaignProfitRank) -> some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            rankRowLayout {
                Text(verbatim: "\(rank.rank). \(rank.campaignName)")
                    .font(LKFont.labelSm)
                    .foregroundStyle(LKColor.textPrimary)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer()
                }

                // 名稱太長時由名稱換行，金額維持原本的大小
                Text(verbatim: profitText(rank.profit))
                    .blSingleLineAmount()
                    .font(LKFont.caption)
                    .monospacedDigit()
                    .foregroundStyle(LKColor.textSecondary)
                    .layoutPriority(1)
            }

            // 排行的長條是圖表，和類別排行用同一種樣式
            ProgressView(value: min(max(rank.ratio, 0), 1))
                .progressViewStyle(
                    BLProgressViewStyle(tint: LKColor.brand, track: LKColor.bgInset)
                )
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Method

private extension InsightsCampaignProfitCard {

    /// 排行列的排列版面，標準字級橫排，無障礙字級時金額另起一列
    var rankRowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing0))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }

    /// 毛利的顯示文字，讀不懂時為「—」
    ///
    /// - Parameter profit: 開團的毛利
    /// - Returns: 台幣金額或「—」
    func profitText(_ profit: Decimal?) -> String {
        OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(profit)
    }
}

// MARK: - Preview

#Preview("insights.chart.label.campaignProfitRanking") {
    InsightsCampaignProfitCard(
        onCampaignTapped: { _ in
        },
        ranks: [
            CampaignProfitRank(
                id: "campaign-1",
                rank: 1,
                campaignName: "日韓美妝團",
                profit: 12_800,
                ratio: 1
            ),
            CampaignProfitRank(
                id: "campaign-2",
                rank: 2,
                campaignName: "東京零食團",
                profit: 7_900,
                ratio: 0.62
            ),
        ]
    )
    .padding()
}
