//
//  FeeItemManagementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 費用項目的管理畫面，表單與提示由分欄層的 `FeeItemManagementPresentations` 呈現
struct FeeItemManagementView: View {

    // MARK: - Properties

    /// App 語系，供比例與金額的文字格式化
    @Environment(\.locale) private var locale

    /// 畫面顯示的值
    let viewState: FeeItemManagementViewState

    /// 把使用者的操作交給費用項目管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.feeitems.FeeItemManagementIntent
    ) -> Void

    // MARK: - Body

    /// 顯示費用項目清單與操作入口
    var body: some View {
        LookupItemList(
            footerText: nil,
            hasLoaded: viewState.hasLoaded,
            hasLoadFailed: viewState.hasLoadFailed,
            items: viewState.itemNames,
            kind: .feeItem,
            rowAction: .edit
        ) {
            feeItemRow(for: $0)
        } onDelete: {
            send(FeeItemManagementIntent.DeleteButtonTapped(name: $0))
        } onEdit: {
            send(FeeItemManagementIntent.EditButtonTapped(name: $0))
        }
        .onAppear {
            // Store 建立時就開始讀取並隨更多堆疊保留，再次出現時只有上次讀取失敗才要重讀
            guard viewState.hasLoadFailed else {
                return
            }
            send(FeeItemManagementIntent.RetryRequested.shared)
        }
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.root)
        .navigationTitle(Text(LookupCatalogKind.feeItem.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                addButton
            }
        }
    }
}

// MARK: - Private Views

private extension FeeItemManagementView {

    /// 組出費用項目的列內容，名稱為主要文字，副標題為算法及數值，朗讀時副標題作為數值
    ///
    /// - Parameter name: 費用項目名稱
    /// - Returns: 名稱與副標題的列內容
    @ViewBuilder
    func feeItemRow(for name: String) -> some View {
        if let subtitle = viewState.item(named: name)?.subtitle(locale: locale) {
            VStack(alignment: .leading) {
                Text(verbatim: name)

                Text(subtitle)
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text(subtitle))
        } else {
            Text(verbatim: name)
        }
    }

    /// 新增費用項目的入口
    var addButton: some View {
        Button {
            send(FeeItemManagementIntent.AddButtonTapped.shared)
        } label: {
            // icon-only 只留 +，完整標題留作無障礙標籤、新增流程標題仍顯示於 sheet
            Label(LookupCatalogKind.feeItem.addButtonTitle, systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.addButton)
    }
}

// MARK: - Nested Types

private extension FeeItemManagementView {

    /// 這個畫面送給共用 Store 的意圖
    typealias FeeItemManagementIntent = SharedPresentation.lookups.feeitems.FeeItemManagementIntent
}

// MARK: - Preview

#if DEBUG

#Preview("費用項目管理") {
    NavigationStack {
        FeeItemManagementView(viewState: .sample, send: { _ in })
    }
}

#endif
