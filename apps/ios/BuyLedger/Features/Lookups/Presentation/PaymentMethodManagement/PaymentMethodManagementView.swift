//
//  PaymentMethodManagementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 付款方式的管理畫面，表單與提示由分欄層的 `PaymentMethodManagementPresentations` 呈現
struct PaymentMethodManagementView: View {

    // MARK: - Properties

    /// 畫面顯示的值
    let viewState: PaymentMethodManagementViewState

    /// 把使用者的操作交給付款方式管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent
    ) -> Void

    // MARK: - Body

    /// 顯示付款方式清單與操作入口
    var body: some View {
        LookupItemList(
            footerText: "orders.lookup.message.paymentMethodGuide",
            hasLoaded: viewState.hasLoaded,
            hasLoadFailed: viewState.hasLoadFailed,
            items: viewState.names,
            kind: .paymentMethod,
            rowAction: .edit
        ) {
            LookupItemRow(classification: viewState.classification(for: $0), name: $0)
        } onDelete: {
            send(PaymentMethodManagementIntent.DeleteTapped(name: $0))
        } onEdit: {
            send(PaymentMethodManagementIntent.EditTapped(name: $0))
        }
        .onAppear {
            // Store 建立時就開始讀取並隨更多堆疊保留，再次出現時只有上次讀取失敗才要重讀
            guard viewState.hasLoadFailed else {
                return
            }
            send(PaymentMethodManagementIntent.RetryRequested.shared)
        }
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.root)
        .navigationTitle(Text(LookupCatalogKind.paymentMethod.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                addButton
            }
        }
    }
}

// MARK: - Private Views

private extension PaymentMethodManagementView {

    /// 新增付款方式的入口
    var addButton: some View {
        Button {
            send(PaymentMethodManagementIntent.AddTapped.shared)
        } label: {
            // icon-only 只留 +，完整標題留作無障礙標籤、新增流程標題仍顯示於 sheet
            Label(LookupCatalogKind.paymentMethod.addButtonTitle, systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.addButton)
    }
}

// MARK: - Nested Types

private extension PaymentMethodManagementView {

    /// 這個畫面送給共用 Store 的意圖
    typealias PaymentMethodManagementIntent
        = SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent
}

// MARK: - Preview

#if DEBUG

#Preview("付款方式管理") {
    NavigationStack {
        PaymentMethodManagementView(viewState: .sample, send: { _ in })
    }
}

#Preview("付款方式載入失敗") {
    NavigationStack {
        PaymentMethodManagementView(
            viewState: .makeSample(hasLoaded: false, hasLoadFailed: true),
            send: { _ in }
        )
    }
}

#endif
