//
//  DashboardOngoingCampaignsSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 總覽的「進行中的開團」區段：各團的筆數、金額與到貨／收款進度，沒有進行中的開團時不顯示
struct DashboardOngoingCampaignsSection: View {

    // MARK: - Properties

    /// 目前的動態字級；輔助使用字級時名稱與摘要改為上下排列，摘要可以換行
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
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                Text("dashboard.overview.label.activeCampaigns")
                    .font(LKFont.headline)
                    .foregroundStyle(LKColor.textPrimary)

                LKCard {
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
        VStack(spacing: LKSpacing.spacing12) {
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

        return VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            detailLayout {
                Text(campaign.name)
                    .font(LKFont.label)
                    .foregroundStyle(LKColor.textPrimary)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: LKSpacing.spacing0)
                }

                Text(
                    LocalizedStringResource(
                        "dashboard.overview.label.campaignOrderSummary",
                        defaultValue: "\(campaign.orderCount)\(receivables)"
                    )
                )
                // 筆數與金額之間可以換行，輔助使用字級放不下時換行而不縮小
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .font(LKFont.caption)
                .foregroundStyle(LKColor.textSecondary)
                .monospacedDigit()
                .layoutPriority(1)
            }

            progressItem(
                title: "campaigns.list.label.arrived",
                trailingText: campaign.arrivedCount.formatted(
                    .progressCount(total: campaign.expectedArrivalCount)
                ),
                value: campaign.arrivalRatio,
                usesSuccessTone: false
            )

            progressItem(
                title: "orders.detail.label.payment",
                trailingText: OptionalPlaceholderFormatStyle(.twd(locale: locale))
                    .format(campaign.receivedAmount),
                value: campaign.receivedRatio,
                usesSuccessTone: true
            )
        }
    }

    /// 組出一項進度：標題與目前值，下方是進度條，整項合併朗讀
    ///
    /// - Parameters:
    ///   - title: 進度的名稱
    ///   - trailingText: 原樣顯示的目前值
    ///   - value: 完成比例 (0 ~ 1)
    ///   - usesSuccessTone: 進度條是否用成功色
    /// - Returns: 一項進度 view
    func progressItem(
        title: LocalizedStringResource,
        trailingText: String,
        value: Double,
        usesSuccessTone: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            detailLayout {
                Text(title)
                    .font(LKFont.labelSm)
                    .foregroundStyle(LKColor.textPrimary)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer()
                }

                Text(trailingText)
                    .blSingleLineAmount()
                    .font(LKFont.caption)
                    .foregroundStyle(LKColor.textSecondary)
                    .monospacedDigit()
                    .layoutPriority(1)
            }

            // 名稱由上方的文字朗讀，進度條不帶標題，合併朗讀才不會唸兩次
            LKProgress(String(), value: value, usesSuccessTone: usesSuccessTone)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Method

private extension DashboardOngoingCampaignsSection {

    /// 名稱與數值的排列：一般字級左右並排，輔助使用的字級上下排列
    var detailLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing2))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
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
