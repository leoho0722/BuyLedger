//
//  CampaignDetailView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/30.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 開團詳情的清單容器與編輯、狀態、結團、刪除選單
struct CampaignDetailView: View {

    // MARK: - Properties

    /// 開團詳情共用 Store 的宿主，提供畫面的值
    let host: CampaignDetailStoreFactory.Host

    /// 把使用者的操作交給開團詳情的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.campaigns.CampaignDetailIntent
    ) -> Void

    // MARK: - Body

    /// 依讀取結果呈現讀取中、讀取失敗或三個詳情區段
    var body: some View {
        content
            .navigationTitle(Text("orders.general.label.campaignDetails"))
            .navigationBarTitleDisplayMode(.inline)
            // 結團與刪除確認、寫入錯誤都由開團容器的 alert 呈現
            // 收款錯誤由 `OrdersView` 的 alert 呈現
    }
}

// MARK: - Private Views

private extension CampaignDetailView {

    /// 依讀取結果切換內容；開團已不存在時停在讀取中，由父層收到輸出後關閉
    @ViewBuilder
    var content: some View {
        switch host.viewState.content {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed:
            BLLoadFailureView(
                message: "campaigns.list.message.campaignsLoadFailed",
                onRetry: {
                    send(CampaignDetailIntent.RetryRequested.shared)
                },
                retryIdentifier: BLAccessibilityID.Campaigns.detailLoadFailureRetryButton
            )
            .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailLoadFailure)

        case .loaded(let content):
            detail(for: content)
        }
    }

    /// 組合開團詳情清單，依序排列資訊、結算與分貨三區段
    ///
    /// 訂單讀取失敗時顯示說明與重試鍵；讀到過訂單時結算與分貨保留上一次的內容
    ///
    /// - Parameter content: 開團資訊與它的結算、分貨
    /// - Returns: 詳情清單與工具列
    func detail(for content: CampaignDetailContent) -> some View {
        List {
            CampaignDetailInfoSection(content: content)

            if let figures = content.figures {
                if content.isOrderReadFailed {
                    Section {
                        ordersLoadFailureRow
                    }
                }

                CampaignDetailSettlementSection(settlement: figures.settlement)

                distributionSection(rows: figures.distribution)
            } else {
                Section("campaigns.detail.label.campaignSettlement") {
                    ordersLoadFailureRow
                }
            }
        }
        .blReadableScrollContent(.text)
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailRoot)
        .toolbar {
            actionsToolbar(for: content)
        }
    }

    /// 客戶分貨區段，切換篩選與收款都交給共用 Store
    ///
    /// - Parameter rows: 可見的分貨列
    /// - Returns: 客戶分貨區段
    func distributionSection(rows: [CampaignDistributionItem]) -> some View {
        CampaignDetailDistributionSection(
            emptyMessage: host.viewState.distributionEmptyMessage,
            isShowingUnpaidOnly: host.viewState.isShowingUnpaidOnly,
            onReceiptToggle: {
                send(CampaignDetailIntent.ReceiptToggleTapped(orderId: $0))
            },
            onUnpaidOnlyChange: {
                send(CampaignDetailIntent.UnpaidOnlyToggled(isOn: $0))
            },
            rows: rows
        )
    }

    /// 訂單讀取失敗的說明與重試鍵
    var ordersLoadFailureRow: some View {
        CampaignOrdersLoadFailureRow(
            messageIdentifier: BLAccessibilityID.Campaigns.detailOrdersLoadFailure,
            onRetry: {
                send(CampaignDetailIntent.RetryRequested.shared)
            },
            retryIdentifier: BLAccessibilityID.Campaigns.detailOrdersLoadFailureRetryButton
        )
    }

    /// 建立工具列的更多選單，包含編輯、改狀態、結團與刪除；寫入中不能再變更、結團或刪除
    ///
    /// - Parameter content: 目前的詳情內容
    /// - Returns: 工具列內容
    @ToolbarContentBuilder
    func actionsToolbar(for content: CampaignDetailContent) -> some ToolbarContent {
        let isWriting = host.viewState.isWriting

        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button {
                    send(CampaignDetailIntent.EditTapped.shared)
                } label: {
                    Label("campaigns.list.label.editCampaign", systemImage: "pencil")
                }
                .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailEditButton)

                Picker("orders.list.label.status", selection: status(of: content)) {
                    ForEach(CampaignStatus.allCases) {
                        Text($0.title)
                            .tag($0)
                    }
                }
                .disabled(isWriting)

                Button {
                    send(CampaignDetailIntent.SettleTapped.shared)
                } label: {
                    Label {
                        Text(content.settleActionTitle)
                    } icon: {
                        Image(systemName: "checkmark.seal")
                    }
                }
                .disabled(content.isSettled || isWriting)
                .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailSettleButton)

                Divider()

                // 列表的長按刪除保留，這裡提供不依賴手勢的可見替代入口
                Button(role: .destructive) {
                    send(CampaignDetailIntent.DeleteTapped.shared)
                } label: {
                    Label("orders.general.label.deleteCampaign", systemImage: "trash")
                }
                .disabled(isWriting)
                .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailDeleteButton)
            } label: {
                Label("common.action.label.more", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailMoreButton)
        }
    }
}

// MARK: - Nested Types

private extension CampaignDetailView {

    /// 這個畫面送給共用 Store 的意圖
    typealias CampaignDetailIntent = SharedPresentation.campaigns.CampaignDetailIntent
}

// MARK: - Private Method

private extension CampaignDetailView {

    /// 狀態選擇器的綁定，選取後送出 `StatusSelected`
    ///
    /// - Parameter content: 目前的詳情內容
    /// - Returns: 收單狀態的綁定
    func status(of content: CampaignDetailContent) -> Binding<CampaignStatus> {
        Binding {
            content.status
        } set: {
            send(CampaignDetailIntent.StatusSelected(status: $0.sharedCampaignStatus))
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的開團詳情
///
/// - Parameter viewState: 預覽顯示的固定內容
/// - Returns: 帶導覽列的開團詳情
@MainActor
private func detailPreview(_ viewState: CampaignDetailViewState) -> some View {
    NavigationStack {
        CampaignDetailView(
            host: CampaignDetailStoreFactory.Handle(fixed: viewState).host,
            send: { _ in }
        )
    }
}

#Preview("orders.general.label.campaignDetails") {
    detailPreview(.sample)
}

#Preview("開團詳情讀不到訂單") {
    detailPreview(.makeSample(content: .loaded(.makeSampleOrderReadFailed(figures: nil))))
}

#Preview("開團詳情載入失敗") {
    detailPreview(.makeSample(content: .failed))
}

#endif
