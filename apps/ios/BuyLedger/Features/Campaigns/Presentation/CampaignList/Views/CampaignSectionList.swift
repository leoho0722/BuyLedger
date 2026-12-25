//
//  CampaignSectionList.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import LeoKit
import SwiftUI

/// 開團列表的日期區段清單：區段標題、子群組標題與卡片內可點擊的開團列
struct CampaignSectionList: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 分隔線的高度，列內距保留此高度給卡片內分隔線
    @Environment(\.pixelLength) private var pixelLength

    /// 區段標題格式化使用的日期脈絡，用來判斷「今天」「昨天」；系統不認得時區時為 `nil`
    let dateContext: CampaignDateContext?

    /// 是否讀不到訂單，讀不到時最上方顯示說明與重試鍵
    let isOrderReadFailed: Bool

    /// 是否在每列顯示開團日期，按年分組時為 `true`
    let isShowingOpenDate: Bool

    /// 長按選單刪除開團的動作
    let onDelete: (Campaign.ID) -> Void

    /// 長按選單編輯開團的動作
    let onEdit: (Campaign.ID) -> Void

    /// 讀不到訂單時重新讀取的動作
    let onRetry: () -> Void

    /// 要呈現的頂層日期區段，依日期由新到舊排序
    let sections: [CampaignDateSection]

    /// 目前選取的開團識別值綁定，供原生分欄導覽使用
    let selection: Binding<Campaign.ID?>

    // MARK: - Body

    /// 依序呈現各頂層區段的列表容器；標題為無背景的列，每筆開團為原生選取列並承載卡片外觀
    var body: some View {
        List(selection: selection) {
            if isOrderReadFailed {
                ordersLoadFailureRow
            }

            ForEach(Array(sections.enumerated()), id: \.element.id) { sectionIndex, section in
                sectionTitleRow(section, isFirst: sectionIndex == 0)

                ForEach(
                    Array(section.subgroups.enumerated()),
                    id: \.element.id
                ) { subgroupIndex, subgroup in
                    if let title = subgroup.title {
                        subgroupTitleRow(title, isFirst: subgroupIndex == 0)
                    }

                    ForEach(
                        Array(subgroup.campaigns.enumerated()),
                        id: \.element.id
                    ) { index, campaign in
                        campaignRow(
                            campaign,
                            position: BLCardRowPosition(
                                index: index,
                                count: subgroup.campaigns.count
                            )
                        )
                    }
                }
            }
        }
        .contentMargins(
            .vertical,
            EdgeInsets(
                top: LKSpacing.spacing8,
                leading: LKSpacing.spacing0,
                bottom: LKSpacing.spacing16 - BLCardRowMetrics.edgeRoom,
                trailing: LKSpacing.spacing0
            ),
            for: .scrollContent
        )
        // 不讓系統最小列高撐高較矮的標題列
        .environment(\.defaultMinListRowHeight, 0)
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.listRoot)
        .navigationLinkIndicatorVisibility(.hidden)
    }
}

// MARK: - Private Views

private extension CampaignSectionList {

    /// 清單最上方的訂單讀取失敗說明與重試鍵
    var ordersLoadFailureRow: some View {
        CampaignOrdersLoadFailureRow(
            messageIdentifier: BLAccessibilityID.Campaigns.listOrdersLoadFailure,
            onRetry: onRetry,
            retryIdentifier: BLAccessibilityID.Campaigns.listOrdersLoadFailureRetryButton
        )
        .padding(.horizontal, LKSpacing.spacing16)
        .listRowInsets(
            EdgeInsets(
                top: LKSpacing.spacing0,
                leading: LKSpacing.spacing0,
                bottom: LKSpacing.spacing8,
                trailing: LKSpacing.spacing0
            )
        )
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    /// 建立頂層區段的標題列，與其下第一個元素之間的間距由列內距維持
    ///
    /// - Parameters:
    ///   - section: 要呈現的頂層區段
    ///   - isFirst: 是否為清單的第一個區段
    /// - Returns: 區段標題列
    func sectionTitleRow(_ section: CampaignDateSection, isFirst: Bool) -> some View {
        titleText(section.title)
            .padding(.horizontal, LKSpacing.spacing16)
            .font(LKFont.subhead.weight(.bold))
            .foregroundStyle(LKColor.textPrimary)
            .listRowInsets(
                EdgeInsets(
                    top: isFirst
                        ? LKSpacing.spacing0
                        : LKSpacing.spacing16 - BLCardRowMetrics.edgeRoom,
                    leading: LKSpacing.spacing0,
                    bottom: sectionTitleBottomInset(section),
                    trailing: LKSpacing.spacing0
                )
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// 依日期脈絡與 `locale` 格式化區段與子群組的標題文字；沒有日期脈絡時顯示「—」
    ///
    /// - Parameter title: 尚未格式化的標題內容
    /// - Returns: 已依 `locale` 解析的今天、昨天或格式化日期文字
    func titleText(_ title: CampaignSectionTitle) -> Text {
        guard let dateContext else {
            return Text(verbatim: "—")
        }
        return Text(
            title,
            format: .campaignSectionTitle(
                now: dateContext.now,
                calendar: dateContext.calendar,
                locale: locale
            )
        )
    }

    /// 建立子群組標題列，與其下卡片之間的間距由列內距維持
    ///
    /// - Parameters:
    ///   - title: 子群組標題
    ///   - isFirst: 是否緊接在頂層區段標題之後
    /// - Returns: 子群組標題列
    func subgroupTitleRow(_ title: CampaignSectionTitle, isFirst: Bool) -> some View {
        titleText(title)
            .padding(.horizontal, LKSpacing.spacing16)
            .padding(.top, LKSpacing.spacing8)
            .font(LKFont.footnote.weight(.semibold))
            .foregroundStyle(LKColor.textSecondary)
            .listRowInsets(
                EdgeInsets(
                    top: isFirst
                        ? LKSpacing.spacing0
                        : LKSpacing.spacing8 - BLCardRowMetrics.edgeRoom,
                    leading: LKSpacing.spacing0,
                    bottom: LKSpacing.spacing8 - BLCardRowMetrics.edgeRoom,
                    trailing: LKSpacing.spacing0
                )
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// 建立單一開團列，點擊更新原生選取，長按可編輯或刪除；卡片外觀由列背景承擔
    ///
    /// - Parameters:
    ///   - campaign: 對應的開團
    ///   - position: 開團在子群組卡片中的位置
    /// - Returns: 開團列 view
    func campaignRow(_ campaign: CampaignListItem, position: BLCardRowPosition) -> some View {
        let isSelected = selection.wrappedValue == campaign.id

        return NavigationLink(value: campaign.id) {
            rowContent(campaign, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.row(campaignID: campaign.id))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .contextMenu {
            rowContextMenu(campaignID: campaign.id)
        }
        .listRowInsets(position.cardRowInsets(dividerHeight: pixelLength))
        .listRowSeparator(.hidden)
        .listRowBackground(CampaignCardRowBackground(position: position))
    }

    /// 建立開團列卡片內部內容，目前詳情的開團在內容後方以淡品牌色圓角底標示
    ///
    /// - Parameters:
    ///   - campaign: 對應的開團
    ///   - isSelected: 是否為目前詳情對應的開團
    /// - Returns: 開團列內容 view
    func rowContent(_ campaign: CampaignListItem, isSelected: Bool) -> some View {
        CampaignRow(
            campaign: campaign,
            dateText: isShowingOpenDate ? openDateText(campaign) : nil
        )
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if isSelected {
                // 內縮後圓角與卡片同心，角落不超出卡片
                LKShape.md
                    .inset(by: LKSpacing.spacing4)
                    .fill(LKColor.brand.opacity(LKOpacity.opacitySelectedLayer))
            }
        }
        .contentShape(Rectangle())
    }

    /// 建立開團列長按選單
    ///
    /// - Parameter campaignID: 對應的開團識別值
    /// - Returns: 長按選單 view
    @ViewBuilder
    func rowContextMenu(campaignID: Campaign.ID) -> some View {
        Button {
            onEdit(campaignID)
        } label: {
            Label("common.action.button.edit", systemImage: "pencil")
        }

        Button(role: .destructive) {
            onDelete(campaignID)
        } label: {
            Label("common.action.button.delete", systemImage: "trash")
        }
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.rowDeleteButton)
    }
}

// MARK: - Private Method

private extension CampaignSectionList {

    /// 按年分組時列上的開團日期；沒有日期脈絡時顯示「—」
    ///
    /// - Parameter campaign: 對應的開團
    /// - Returns: 月、日與星期
    func openDateText(_ campaign: CampaignListItem) -> String {
        guard let dateContext else {
            return "—"
        }
        return campaign.openDate.formatted(
            .monthDayWeekday(calendar: dateContext.calendar, locale: locale)
        )
    }

    /// 計算區段標題列的底部內距；下方緊接子標題時卡片的外緣留白已由子標題的內距承擔
    ///
    /// - Parameter section: 要呈現的頂層區段
    /// - Returns: 區段標題列的底部內距
    func sectionTitleBottomInset(_ section: CampaignDateSection) -> CGFloat {
        let isFollowedBySubgroupTitle = section.subgroups.first?.title != nil
        return isFollowedBySubgroupTitle
            ? LKSpacing.spacing8
            : LKSpacing.spacing8 - BLCardRowMetrics.edgeRoom
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的日期區段清單
///
/// - Parameter viewState: 預覽顯示的固定內容
/// - Returns: 帶導覽列的日期區段清單
@MainActor @ViewBuilder
private func sectionListPreview(_ viewState: CampaignListViewState) -> some View {
    if case .sections(let sections, let dateContext) = viewState.content {
        NavigationStack {
            CampaignSectionList(
                dateContext: dateContext,
                isOrderReadFailed: viewState.isOrderReadFailed,
                isShowingOpenDate: viewState.grouping == .year,
                onDelete: { _ in },
                onEdit: { _ in },
                onRetry: {},
                sections: sections,
                selection: .constant(nil)
            )
        }
    }
}

#Preview("依日分組") {
    sectionListPreview(.sample)
}

#Preview("讀不到訂單") {
    sectionListPreview(
        .makeSample(
            items: CampaignListItem.samples.map { $0.removingFigures() },
            isOrderReadFailed: true
        )
    )
}

#Preview("依年分組顯示開團日期") {
    sectionListPreview(.makeSample(items: CampaignListItem.samples, grouping: .year))
}

#endif
