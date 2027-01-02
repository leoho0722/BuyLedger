//
//  OrderDetailView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// iPhone 推入詳情與 iPad 詳情欄共用的訂單詳情畫面，提供內容、導覽列標題與工具列
///
/// 刪除確認與通知由父層呈現，才能和其他 sheet 與 alert 排隊
struct OrderDetailView: View {

    // MARK: - Properties

    /// 訂單詳情目前可用的水平尺寸分類
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// 訂單詳情顯示的值
    let viewState: OrderDetailViewState

    /// 把使用者的操作交給訂單詳情的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.orderdetail.OrderDetailIntent
    ) -> Void

    // MARK: - Body

    /// 呈現選取訂單的資料、成本拆解與操作入口
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .background {
                toolbarCarrier
            }
    }
}

// MARK: - Private Views

private extension OrderDetailView {

    /// 依讀取結果切換內容；訂單已不存在時停在讀取中，由父層收到輸出後關閉
    @ViewBuilder
    var content: some View {
        switch viewState.content {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed:
            BLLoadFailureView(
                message: "orders.general.message.ordersLoadFailed",
                onRetry: {
                    send(OrderDetailIntent.RetryRequested.shared)
                },
                retryIdentifier: BLAccessibilityID.Orders.detailLoadFailureRetryButton
            )
            .accessibilityIdentifier(BLAccessibilityID.Orders.detailLoadFailure)

        case .loaded(let content):
            OrderDetailContentView(content: content)
                .navigationTitle(Text(verbatim: content.customerName))
        }
    }

    /// 水平尺寸分類改變時重建工具列貢獻者，繞過 SwiftUI 缺陷 FB15300614 並保留詳情內容
    var toolbarCarrier: some View {
        Color.clear
            .toolbar {
                if let content = viewState.loadedContent {
                    OrderDetailToolbarContent(
                        content: content,
                        isSaving: viewState.isSaving,
                        send: send
                    )
                }
            }
            .id(horizontalSizeClass)
    }
}

// MARK: - Nested Types

private extension OrderDetailView {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderDetailIntent = SharedPresentation.orderdetail.OrderDetailIntent
}

// MARK: - Preview

#if DEBUG

#Preview("訂單詳情") {
    NavigationStack {
        OrderDetailView(viewState: .sample, send: { _ in })
    }
}

#Preview("訂單詳情 · 詳情欄寬度") {
    NavigationStack {
        OrderDetailView(viewState: .sample, send: { _ in })
    }
    .frame(width: 704, height: 768)
}

#Preview("訂單詳情載入失敗") {
    NavigationStack {
        OrderDetailView(viewState: .makeSample(content: .failed), send: { _ in })
    }
}

#endif
