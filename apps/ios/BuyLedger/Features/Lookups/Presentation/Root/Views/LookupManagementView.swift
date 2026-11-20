//
//  LookupManagementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import ComposableArchitecture
import SwiftUI

/// 商品類別與對帳狀態的管理畫面，表單與提示由分欄層的 `LookupManagementPresentations` 呈現
struct LookupManagementView: View {

    // MARK: - Properties

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<LookupManagementFeature>

    // MARK: - Body

    /// 顯示主檔清單與操作入口
    var body: some View {
        LookupItemList(
            footerText: nil,
            hasLoadFailed: store.hasLoadFailed,
            items: store.items,
            kind: store.state.kind.catalogKind,
            rowAction: .rename
        ) {
            Text($0)
        } onDelete: {
            store.send(.view(.deleteButtonTapped(name: $0)))
        } onEdit: {
            store.send(.view(.renameButtonTapped(name: $0)))
        }
        .task {
            // task-finish-exempt: 讀取完整目錄但只採用本頁種類的項目，以 `hasLoaded` 擋重讀，離開時取消後下次進入會重讀，不影響共用目錄的載入旗標
            await store.send(.view(.task)).finish()
        }
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.root)
        .navigationTitle(Text(store.state.kind.catalogKind.title))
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
            store.send(.view(.addButtonTapped))
        } label: {
            // icon-only 只留 +，完整標題留作無障礙標籤、新增流程標題仍顯示於 sheet
            Label(store.state.kind.catalogKind.addButtonTitle, systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.addButton)
    }
}

// MARK: - Preview

#Preview("商品類別管理") {
    NavigationStack {
        LookupManagementView(
            store: {
                var state = LookupManagementFeature.State(kind: .category)
                state.$catalog.withLock {
                    $0.categories = ["服飾", "美妝", "精品"]
                }
                state.hasLoaded = true
                return Store(initialState: state) {
                    LookupManagementFeature()
                }
            }()
        )
    }
}

#Preview("商品類別空狀態") {
    NavigationStack {
        LookupManagementView(
            store: {
                var state = LookupManagementFeature.State(kind: .category)
                state.$catalog.withLock {
                    $0.categories = []
                }
                state.hasLoaded = true
                return Store(initialState: state) {
                    LookupManagementFeature()
                }
            }()
        )
    }
}

#Preview("商品類別載入失敗") {
    NavigationStack {
        LookupManagementView(
            store: {
                var state = LookupManagementFeature.State(kind: .category)
                state.$catalog.withLock {
                    $0.categories = []
                }
                state.hasLoadFailed = true
                state.hasLoaded = true
                return Store(initialState: state) {
                    LookupManagementFeature()
                }
            }()
        )
    }
}
