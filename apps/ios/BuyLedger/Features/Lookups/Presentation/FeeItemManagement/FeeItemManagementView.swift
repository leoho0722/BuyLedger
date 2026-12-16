//
//  FeeItemManagementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import SwiftUI

/// 費用項目的管理畫面，表單與提示由分欄層的 `FeeItemManagementPresentations` 呈現
struct FeeItemManagementView: View {

    // MARK: - Properties

    /// App 語系，供比例與金額的文字格式化
    @Environment(\.locale) private var locale

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<FeeItemManagementFeature>

    // MARK: - Body

    /// 顯示費用項目清單與操作入口
    var body: some View {
        LookupItemList(
            footerText: nil,
            hasLoadFailed: store.hasLoadFailed,
            items: store.state.itemNames,
            kind: .feeItem,
            rowAction: .edit
        ) {
            feeItemRow(for: $0)
        } onDelete: {
            store.send(.view(.deleteButtonTapped(name: $0)))
        } onEdit: {
            store.send(.view(.editButtonTapped(name: $0)))
        }
        .task {
            // task-finish-exempt: 讀取完整目錄但只採用費用項目的項目，以 `hasLoaded` 擋重讀，離開時取消後下次進入會重讀，不影響共用目錄的載入旗標
            await store.send(.view(.task)).finish()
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
        if let subtitle = store.state.rowSubtitle(forName: name, locale: locale) {
            VStack(alignment: .leading) {
                Text(verbatim: name)

                Text(subtitle)
                    .blTextStyle(.footnote)
                    .foregroundStyle(.blSecondaryLabel)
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
            store.send(.view(.addButtonTapped))
        } label: {
            // icon-only 只留 +，完整標題留作無障礙標籤、新增流程標題仍顯示於 sheet
            Label(LookupCatalogKind.feeItem.addButtonTitle, systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.addButton)
    }
}

// MARK: - Preview

#Preview("費用項目管理") {
    NavigationStack {
        FeeItemManagementView(
            store: {
                var state = FeeItemManagementFeature.State()
                state.$catalog.withLock {
                    $0.feeItems = [
                        FeeItemInfo(
                            name: "平台手續費",
                            calculation: .rate,
                            rateBase: .chargedAmount,
                            rounding: .unrounded,
                            defaultValue: 0.05,
                            appliesToNewOrders: false
                        ),
                        FeeItemInfo(
                            name: "包材費",
                            calculation: .fixedAmount,
                            rateBase: .chargedAmount,
                            rounding: .unrounded,
                            defaultValue: 30,
                            appliesToNewOrders: true
                        ),
                    ]
                }
                state.hasLoaded = true
                return Store(initialState: state) {
                    FeeItemManagementFeature()
                }
            }()
        )
    }
}
