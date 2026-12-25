//
//  DashboardOngoingCampaignsSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 總覽的「進行中的開團」區段：各團的筆數、金額與到貨／收款進度，沒有進行中的開團時不顯示
struct DashboardOngoingCampaignsSection: View {

    // MARK: - Properties

    /// 目前的動態字級；用來在無障礙字級下允許開團名稱換行
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 進行中的開團與各自的訂單彙總
    let campaigns: [DashboardOngoingCampaign]

    /// 把使用者的操作交給總覽頁的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.dashboard.DashboardIntent) -> Void

    // MARK: - Body

    /// 區段標題與裝著各團列的卡片，沒有進行中的開團時為空
    var body: some View {
        if !campaigns.isEmpty {
            VStack(alignment: .leading, spacing: BLSpacing.medium) {
                Text("dashboard.overview.label.activeCampaigns")
                    .blTextStyle(.headline)
                    .foregroundStyle(.blLabel)

                BLCard {
                    rowList
                }
            }
        }
    }
}

// MARK: - Private Views

private extension DashboardOngoingCampaignsSection {

    /// 卡片內依序排列的可點擊開團列，列與列之間以分隔線隔開
    var rowList: some View {
        VStack(spacing: BLSpacing.medium) {
            ForEach(Array(campaigns.enumerated()), id: \.element.id) { index, campaign in
                Button {
                    send(
                        SharedPresentation.dashboard.DashboardIntent.CampaignTapped(
                            name: campaign.name
                        )
                    )
                } label: {
                    campaignRow(campaign: campaign)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(
                    BLAccessibilityID.Dashboard.ongoingCampaignRow(campaignID: campaign.id)
                )

                if index < campaigns.count - 1 {
                    Divider()
                }
            }
        }
    }

    /// 組出單列：團名、筆數／金額與到貨／收款進度
    ///
    /// - Parameter campaign: 進行中的開團與它的訂單彙總
    /// - Returns: 單列 view
    func campaignRow(campaign: DashboardOngoingCampaign) -> some View {
        let receivables = OptionalPlaceholderFormatStyle(.twd(locale: locale))
            .format(campaign.receivables)

        return VStack(alignment: .leading, spacing: BLSpacing.small) {
            HStack(spacing: BLSpacing.small) {
                Text(campaign.name)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .font(BLTypographyStyle.subhead.font.weight(.semibold))
                    .foregroundStyle(.blLabel)

                Spacer(minLength: 0)

                Text(
                    LocalizedStringResource(
                        "dashboard.overview.label.campaignOrderSummary",
                        defaultValue: "\(campaign.orderCount)\(receivables)"
                    )
                )
                .blTextStyle(.caption)
                .foregroundStyle(.blSecondaryLabel)
                .monospacedDigit()
            }

            BLProgressView(
                title: "campaigns.list.label.arrived",
                trailingText: campaign.arrivedCount.formatted(
                    .progressCount(total: campaign.activeCount)
                ),
                value: campaign.deliveryRatio
            )

            BLProgressView(
                tint: .blGreen,
                title: "orders.detail.label.payment",
                trailingText: OptionalPlaceholderFormatStyle(.twd(locale: locale))
                    .format(campaign.receivedAmount),
                value: campaign.receivedRatio
            )
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("dashboard.overview.label.activeCampaigns") {
    DashboardOngoingCampaignsSection(
        campaigns: DashboardOverview.sample.ongoingCampaigns,
        send: { _ in }
    )
    .padding()
}

#endif
