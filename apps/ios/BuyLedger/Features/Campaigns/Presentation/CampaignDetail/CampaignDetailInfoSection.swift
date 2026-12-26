//
//  CampaignDetailInfoSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import LeoKit
import SwiftUI

/// 開團詳情的資訊區段：團名、狀態、日期、訂購提醒與備註
struct CampaignDetailInfoSection: View {

    // MARK: - Properties

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 目前的開團與它的提醒
    let content: CampaignDetailContent

    // MARK: - Body

    /// 依序呈現團名、狀態、日期、訂購提醒與備註
    var body: some View {
        Section("campaigns.detail.label.campaignInformation") {
            campaignName

            statusRow

            dateRows

            reminderRow

            notes
        }
        .labeledContentStyle(CampaignLabeledContentStyle())
    }
}

// MARK: - Private Views

private extension CampaignDetailInfoSection {

    /// 可隨內容換行的團名
    var campaignName: some View {
        Text(content.name)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .font(LKFont.bodyStrong)
            .foregroundStyle(LKColor.textPrimary)
    }

    /// 開團狀態與已結團標記
    var statusRow: some View {
        LabeledContent("orders.list.label.status") {
            badgeLayout {
                LKBadge(
                    AppLanguage.resolve(content.status.title, locale: locale),
                    tone: CampaignStatusStyle.tone(for: content.status),
                    showsDot: true
                )

                if content.isSettled {
                    LKBadge(AppLanguage.resolve("campaigns.list.label.settled", locale: locale))
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailSettledBadge)
                }
            }
        }
    }

    /// 開團日期及有值時顯示的結單、結團日期
    @ViewBuilder
    var dateRows: some View {
        LabeledContent(
            "campaigns.detail.label.openingDate",
            value: content.openDate.formatted(.dateTime.month(.abbreviated).day().locale(locale))
        )

        if let closeDate = content.closeDate {
            LabeledContent(
                "campaigns.detail.label.closeDate",
                value: closeDate.formatted(.dateTime.month(.abbreviated).day().locale(locale))
            )
        }

        if let settledDate = content.settledDate {
            LabeledContent(
                "campaigns.detail.label.closingDate",
                value: settledDate.formatted(.dateTime.month(.abbreviated).day().locale(locale))
            )
        }
    }

    /// 有提醒時顯示日期與時間
    @ViewBuilder
    var reminderRow: some View {
        if let reminderTimestamp = content.reminderTimestamp {
            LabeledContent(
                "campaigns.detail.label.orderReminder",
                value: reminderTimestamp.formatted(
                    .dateTime.month(.abbreviated).day().hour().minute().locale(locale)
                )
            )
        }
    }

    /// 有備註時呈現次要色文字
    @ViewBuilder
    var notes: some View {
        if !content.notes.isEmpty {
            Text(content.notes)
                .font(LKFont.subhead)
                .foregroundStyle(LKColor.textSecondary)
        }
    }
}

// MARK: - Private Method

private extension CampaignDetailInfoSection {

    /// 狀態標記的排列：一般字級左右並排，輔助使用的字級上下排列
    var badgeLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing4))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("campaigns.detail.label.campaignInformation") {
    List {
        CampaignDetailInfoSection(content: .sample)
    }
}

#endif
