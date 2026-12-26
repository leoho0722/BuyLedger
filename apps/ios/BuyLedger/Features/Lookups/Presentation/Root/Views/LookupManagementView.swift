//
//  LookupManagementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 商品類別與對帳狀態的管理畫面，表單與提示由分欄層的 `LookupManagementPresentations` 呈現
struct LookupManagementView: View {

    // MARK: - Properties

    /// 主檔種類，決定標題與說明文字
    let kind: LookupManagedKind

    /// 畫面顯示的值
    let viewState: LookupManagementViewState

    /// 把使用者的操作交給主檔管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.management.LookupManagementIntent
    ) -> Void

    // MARK: - Body

    /// 顯示主檔清單與操作入口
    var body: some View {
        LookupItemList(
            footerText: nil,
            hasLoaded: viewState.hasLoaded,
            hasLoadFailed: viewState.hasLoadFailed,
            items: viewState.names,
            kind: kind.catalogKind,
            rowAction: .rename
        ) {
            Text($0)
        } onDelete: {
            send(LookupManagementIntent.DeleteTapped(name: $0))
        } onEdit: {
            send(LookupManagementIntent.RenameTapped(name: $0))
        }
        .onAppear {
            // Store 建立時就開始讀取並隨更多堆疊保留，再次出現時只有上次讀取失敗才要重讀
            guard viewState.hasLoadFailed else {
                return
            }
            send(LookupManagementIntent.RetryRequested.shared)
        }
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.root)
        .navigationTitle(Text(kind.catalogKind.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                addButton
            }
        }
    }
}

// MARK: - Private Views

private extension LookupManagementView {

    /// 新增主檔項目的入口
    var addButton: some View {
        Button {
            send(LookupManagementIntent.AddTapped.shared)
        } label: {
            // icon-only 只留 +，完整標題留作無障礙標籤、新增流程標題仍顯示於 sheet
            Label(kind.catalogKind.addButtonTitle, systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.addButton)
    }
}

// MARK: - Nested Types

private extension LookupManagementView {

    /// 這個畫面送給共用 Store 的意圖
    typealias LookupManagementIntent
        = SharedPresentation.lookups.management.LookupManagementIntent
}

// MARK: - Preview

#if DEBUG

#Preview("商品類別管理") {
    NavigationStack {
        LookupManagementView(kind: .category, viewState: .sample, send: { _ in })
    }
}

#Preview("商品類別空狀態") {
    NavigationStack {
        LookupManagementView(kind: .category, viewState: .makeSample(), send: { _ in })
    }
}

#Preview("商品類別載入失敗") {
    NavigationStack {
        LookupManagementView(
            kind: .category,
            viewState: .makeSample(hasLoaded: false, hasLoadFailed: true),
            send: { _ in }
        )
    }
}

#endif
