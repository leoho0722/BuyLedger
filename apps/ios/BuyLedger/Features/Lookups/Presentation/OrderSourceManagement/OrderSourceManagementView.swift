//
//  OrderSourceManagementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 訂單來源的管理畫面，表單與提示由分欄層的 `OrderSourceManagementPresentations` 呈現
struct OrderSourceManagementView: View {

    // MARK: - Properties

    /// 畫面顯示的值
    let viewState: OrderSourceManagementViewState

    /// 把使用者的操作交給訂單來源管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
    ) -> Void

    // MARK: - Body

    /// 顯示訂單來源清單與操作入口
    var body: some View {
        LookupItemList(
            footerText: nil,
            hasLoaded: viewState.hasLoaded,
            hasLoadFailed: viewState.hasLoadFailed,
            items: viewState.names,
            kind: .orderSource,
            rowAction: .edit
        ) {
            Text($0)
        } onDelete: {
            send(OrderSourceManagementIntent.DeleteButtonTapped(name: $0))
        } onEdit: {
            send(OrderSourceManagementIntent.EditButtonTapped(name: $0))
        }
        .onAppear {
            // Store 建立時就開始讀取並隨更多堆疊保留，再次出現時只有上次讀取失敗才要重讀
            guard viewState.hasLoadFailed else {
                return
            }
            send(OrderSourceManagementIntent.RetryRequested.shared)
        }
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.root)
        .navigationTitle(Text(LookupCatalogKind.orderSource.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                addButton
            }
        }
    }
}

// MARK: - Private Views

private extension OrderSourceManagementView {

    /// 新增訂單來源的入口
    var addButton: some View {
        Button {
            send(OrderSourceManagementIntent.AddButtonTapped.shared)
        } label: {
            // icon-only 只留 +，完整標題留作無障礙標籤、新增流程標題仍顯示於 sheet
            Label(LookupCatalogKind.orderSource.addButtonTitle, systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.addButton)
    }
}

// MARK: - Nested Types

private extension OrderSourceManagementView {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderSourceManagementIntent
        = SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
}

// MARK: - Preview

#if DEBUG

#Preview("訂單來源管理") {
    NavigationStack {
        OrderSourceManagementView(viewState: .sample, send: { _ in })
    }
}

#Preview("訂單來源空狀態") {
    NavigationStack {
        OrderSourceManagementView(viewState: .makeSample(), send: { _ in })
    }
}

#Preview("訂單來源載入失敗") {
    NavigationStack {
        OrderSourceManagementView(
            viewState: .makeSample(hasLoaded: false, hasLoadFailed: true),
            send: { _ in }
        )
    }
}

#endif
