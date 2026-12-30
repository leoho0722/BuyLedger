//
//  CampaignListView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/30.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 開團列表：顯示每個開團的狀態與彙總進度 (到貨／收款)，點擊進入詳情
struct CampaignListView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 開團清單共用 Store 的宿主，提供畫面的值
    let host: CampaignListStoreFactory.Host

    /// 把使用者的操作交給開團清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.campaigns.CampaignListIntent) -> Void

    /// App 目前選用的顯示語系
    let language: AppLanguage

    /// 清單的原生選取，由持有導覽的父層提供
    let selection: ListSelection

    // MARK: - Body

    /// 依載入狀態切換內容，並掛上根標題、工具列與載入任務
    var body: some View {
        ZStack {
            content
        }
        .background(LKColor.bgCanvas)
        .task {
            // 掛在包住條件內容的單一容器上，條件內容上的 `.task` 會在分支互換時重跑
            send(CampaignListIntent.ScreenAppeared.shared)
        }
        .rootNavigationTitle("orders.detail.title.campaigns", language: language)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                filterMenu

                addCampaignButton
            }
        }
    }
}

// MARK: - Private Views

private extension CampaignListView {

    /// 依載入狀態切換載入中指示、載入失敗畫面、空狀態或區段清單
    @ViewBuilder
    var content: some View {
        switch host.viewState.content {
        case .loading:
            ProgressView()
                .accessibilityIdentifier(BLAccessibilityID.Campaigns.listLoading)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed:
            loadFailure

        case .empty:
            emptyState

        case .filteredEmpty:
            filteredEmptyState

        case .sections(let sections, let dateContext):
            sectionList(sections, dateContext: dateContext)
        }
    }

    /// 顯示載入失敗畫面與重試鍵
    var loadFailure: some View {
        BLLoadFailureView(
            message: "campaigns.list.message.campaignsLoadFailed",
            onRetry: {
                send(CampaignListIntent.RetryRequested.shared)
            },
            retryIdentifier: BLAccessibilityID.Campaigns.listLoadFailureRetryButton
        )
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.listLoadFailure)
    }

    /// 完全沒有開團時的空狀態
    var emptyState: some View {
        LKEmptyState(
            AppLanguage.resolve("orders.edit.label.noCampaigns", locale: locale),
            systemImage: "shippingbox",
            message: AppLanguage.resolve("campaigns.list.message.tapTopright", locale: locale)
        )
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.listEmptyState)
    }

    /// 依日期區段呈現開團，編輯、刪除與選取都轉成列表的操作
    ///
    /// - Parameters:
    ///   - sections: 已依篩選與分組算好的日期區段
    ///   - dateContext: 標題依據的時間與日曆；系統不認得時區時為 `nil`
    /// - Returns: 區段清單 view
    func sectionList(
        _ sections: [CampaignDateSection],
        dateContext: CampaignDateContext?
    ) -> some View {
        CampaignSectionList(
            dateContext: dateContext,
            isOrderReadFailed: host.viewState.isOrderReadFailed,
            isShowingOpenDate: host.viewState.grouping == .year,
            onDelete: {
                send(CampaignListIntent.DeleteRequested(campaignId: $0))
            },
            onEdit: {
                send(CampaignListIntent.EditRequested(campaignId: $0))
            },
            onRetry: {
                send(CampaignListIntent.RetryRequested.shared)
            },
            sections: sections,
            selection: selection
        )
    }

    /// 有開團但目前狀態篩選下沒有符合者時的空狀態
    var filteredEmptyState: some View {
        LKEmptyState(
            AppLanguage.resolve("campaigns.list.label.noMatchingCampaigns", locale: locale),
            systemImage: "line.3.horizontal.decrease.circle",
            message: AppLanguage.resolve(
                "campaigns.list.message.noCampaignsForStatusFilter",
                locale: locale
            )
        )
    }

    /// 工具列的篩選與分組選單
    var filterMenu: some View {
        Menu {
            Picker("campaigns.list.label.campaignStatus", selection: statusFilter) {
                Text("common.action.label.all")
                    .tag(nil as CampaignStatus?)

                ForEach(CampaignStatus.allCases) {
                    statusFilterOption($0)
                }
            }
            .pickerStyle(.inline)

            Menu("campaigns.list.label.display") {
                Picker("campaigns.list.label.group", selection: grouping) {
                    ForEach(CampaignGrouping.allCases) {
                        Text($0.title)
                            .tag($0)
                    }
                }
                .pickerStyle(.inline)
            }
        } label: {
            Label("orders.list.label.filterGroup", systemImage: iconName)
        }
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.filterMenuButton)
    }

    /// 建立對應開團狀態的篩選選項
    ///
    /// - Parameter status: 對應的開團狀態
    /// - Returns: 選項 view
    func statusFilterOption(_ status: CampaignStatus) -> some View {
        Text(status.title)
            .tag(CampaignStatus?.some(status))
    }

    /// 工具列的「新增開團」按鈕
    var addCampaignButton: some View {
        Button {
            send(CampaignListIntent.CreateTapped.shared)
        } label: {
            Image(systemName: "plus")
        }
        .accessibilityLabel(Text("campaigns.list.label.addCampaign"))
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.addButton)
    }
}

// MARK: - Nested Types

private extension CampaignListView {

    /// 這個畫面送給共用 Store 的意圖
    typealias CampaignListIntent = SharedPresentation.campaigns.CampaignListIntent
}

// MARK: - Private Method

private extension CampaignListView {

    /// 篩選與分組選單的圖示，有套用狀態篩選時改用實心圖示
    var iconName: String {
        host.viewState.statusFilter == nil
            ? "line.3.horizontal.decrease.circle"
            : "line.3.horizontal.decrease.circle.fill"
    }

    /// 狀態篩選的綁定
    var statusFilter: Binding<CampaignStatus?> {
        host.binding(
            { $0.statusFilter },
            send: {
                CampaignListIntent.StatusFilterSelected(status: $0?.sharedCampaignStatus)
            }
        )
    }

    /// 分組單位的綁定
    var grouping: Binding<CampaignGrouping> {
        host.binding(
            { $0.grouping },
            send: { CampaignListIntent.GroupingSelected(grouping: $0.sharedCampaignGrouping) }
        )
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的開團清單
///
/// - Parameter viewState: 預覽顯示的固定內容
/// - Returns: 帶導覽列的開團清單
@MainActor private func listPreview(_ viewState: CampaignListViewState) -> some View {
    NavigationStack {
        CampaignListView(
            host: CampaignListStoreFactory.Handle(fixed: viewState).host,
            send: { _ in },
            language: .traditionalChinese,
            selection: ListSelection(read: { nil }, write: { _ in })
        )
    }
}

#Preview("開團列表") {
    listPreview(.sample)
}

#Preview("開團列表載入中") {
    listPreview(.makeSample(content: .loading))
}

#Preview("開團列表空狀態") {
    listPreview(.makeSample(content: .empty))
}

#Preview("開團列表載入失敗") {
    listPreview(.makeSample(content: .failed))
}

#endif
