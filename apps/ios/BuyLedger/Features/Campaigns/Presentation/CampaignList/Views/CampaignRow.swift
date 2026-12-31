//
//  CampaignRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import LeoKit
import SwiftUI

/// 開團列表的單列：團名、狀態、筆數／金額與到貨／收款進度
struct CampaignRow: View {

    // MARK: - Properties

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 對應的開團；讀不到訂單時沒有彙總
    let campaign: CampaignListItem

    /// 按年分組時顯示的開團日期；其他分組為 `nil`
    let dateText: String?

    // MARK: - Body

    /// 單列的畫面內容，合併成單一朗讀單位
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            if let dateText {
                openDateLabel(dateText)
            }

            titleLine

            if let figures = campaign.figures {
                ordersSummary(figures)

                arrivalProgress(figures)

                receiptProgress(figures)
            } else {
                missingSummary
            }
        }
        // 開團列合併成單一朗讀單位，VoiceOver 一次讀出主要資訊
        // 否則輔助技術要逐一走過每個子元素
        .accessibilityElement(children: .combine)
        // 應收金額放在 `accessibilityValue`，讓 UI 測試讀取
        .accessibilityValue(receivables(of: campaign.figures))
    }
}

// MARK: - Private Views

private extension CampaignRow {

    /// 顯示按年分組時列上的開團日期
    ///
    /// - Parameter text: 已格式化的開團日期
    /// - Returns: 次要色的日期標籤
    func openDateLabel(_ text: String) -> some View {
        Text(text)
            .font(LKFont.caption)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 團名與狀態標記，輔助使用的字級把標記排到團名下方
    var titleLine: some View {
        titleLayout {
            Text(campaign.name)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(LKFont.headline)
                // 選取時系統會把預設前景改為單色，固定文字色避免白字疊在白卡上
                .foregroundStyle(LKColor.textPrimary)

            statusBadges
        }
    }

    /// 開團狀態與已結團標記
    var statusBadges: some View {
        VStack(
            alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing,
            spacing: LKSpacing.spacing4
        ) {
            LKBadge(
                AppLanguage(locale: locale).resolve(campaign.status.title),
                tone: CampaignStatusStyle.tone(for: campaign.status),
                showsDot: true
            )

            if campaign.isSettled {
                LKBadge(AppLanguage(locale: locale).resolve("campaigns.list.label.settled"))
            }
        }
    }

    /// 讀不到訂單時的「—」，原因與重試鍵在清單最上方
    var missingSummary: some View {
        Text(verbatim: "—")
            .font(LKFont.subhead)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 顯示訂單筆數與應收金額
    ///
    /// - Parameter figures: 開團的訂單彙總
    /// - Returns: 次要色的彙總文字
    func ordersSummary(_ figures: CampaignListFigures) -> some View {
        Text(
            LocalizedStringResource(
                "common.general.label.ldOrders2",
                defaultValue: "\(figures.orderCount)\(receivables(of: figures))"
            )
        )
        .font(LKFont.subhead)
        .foregroundStyle(LKColor.textSecondary)
        .blSingleLineAmount()
    }

    /// 顯示到貨進度
    ///
    /// - Parameter figures: 開團的訂單彙總
    /// - Returns: 到貨筆數與進度條
    func arrivalProgress(_ figures: CampaignListFigures) -> some View {
        CampaignProgressItem(
            title: "campaigns.list.label.arrived",
            trailingText: figures.arrivedCount.formatted(
                .progressCount(total: figures.expectedArrivalCount)
            ),
            value: figures.arrivalRatio
        )
    }

    /// 顯示收款進度與已收金額
    ///
    /// - Parameter figures: 開團的訂單彙總
    /// - Returns: 已收金額與進度條
    func receiptProgress(_ figures: CampaignListFigures) -> some View {
        CampaignProgressItem(
            title: "orders.detail.label.payment",
            trailingText: figures.receivedAmount.formatted(
                .optionalPlaceholder(.twd(locale: locale))
            ),
            value: figures.receivedRatio,
            tint: .blGreen
        )
    }
}

// MARK: - Private Method

private extension CampaignRow {

    /// 團名與標記的排列：一般字級左右並排，輔助使用的字級上下排列
    var titleLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: LKSpacing.spacing8))
    }

    /// 應收金額文字；讀不到訂單或數值讀不懂時顯示「—」
    ///
    /// - Parameter figures: 開團的訂單彙總
    /// - Returns: 依 App 語系格式化的金額
    func receivables(of figures: CampaignListFigures?) -> String {
        (figures?.receivables).formatted(.optionalPlaceholder(.twd(locale: locale)))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("進行中開團") {
    CampaignRow(campaign: CampaignListItem.samples[0], dateText: nil)
        .padding(LKSpacing.spacing16)
}

#Preview("讀不到訂單") {
    CampaignRow(campaign: CampaignListItem.samples[0].removingFigures(), dateText: nil)
        .padding(LKSpacing.spacing16)
}

#Preview("已結團且顯示開團日期") {
    CampaignRow(campaign: CampaignListItem.samples[1], dateText: "2026 年 3 月 1 日 週日")
        .padding(LKSpacing.spacing16)
}

#endif
