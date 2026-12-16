//
//  OrderSourceManagementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import SwiftUI

/// 訂單來源的管理畫面，表單與提示由分欄層的 `OrderSourceManagementPresentations` 呈現
struct OrderSourceManagementView: View {

    // MARK: - Properties

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<OrderSourceManagementFeature>

    // MARK: - Body

    /// 顯示訂單來源清單與操作入口
    var body: some View {
        LookupItemList(
            footerText: nil,
            hasLoadFailed: store.hasLoadFailed,
            items: store.items,
            kind: .orderSource,
            rowAction: .edit
        ) {
            Text($0)
        } onDelete: {
            store.send(.view(.deleteButtonTapped(name: $0)))
        } onEdit: {
            store.send(.view(.editButtonTapped(name: $0)))
        }
        .task {
            // task-finish-exempt: 讀取完整目錄但只採用訂單來源的項目，以 `hasLoaded` 擋重讀，離開時取消後下次進入會重讀，不影響共用目錄的載入旗標
            await store.send(.view(.task)).finish()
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
            store.send(.view(.addButtonTapped))
        } label: {
            // icon-only 只留 +，完整標題留作無障礙標籤、新增流程標題仍顯示於 sheet
            Label(LookupCatalogKind.orderSource.addButtonTitle, systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.addButton)
    }
}

// MARK: - Preview

#Preview("訂單來源管理") {
    NavigationStack {
        OrderSourceManagementView(
            store: {
                var state = OrderSourceManagementFeature.State()
                state.$catalog.withLock {
                    $0.orderSourceInfos = ["蝦皮", "Instagram", "朋友推薦"].map {
                        OrderSourceInfo(name: $0, fees: [], acceptedPaymentMethods: [])
                    }
                }
                state.hasLoaded = true
                return Store(initialState: state) {
                    OrderSourceManagementFeature()
                }
            }()
        )
    }
}

#Preview("訂單來源空狀態") {
    NavigationStack {
        OrderSourceManagementView(
            store: {
                var state = OrderSourceManagementFeature.State()
                state.$catalog.withLock {
                    $0.orderSourceInfos = []
                }
                state.hasLoaded = true
                return Store(initialState: state) {
                    OrderSourceManagementFeature()
                }
            }()
        )
    }
}

#Preview("訂單來源載入失敗") {
    NavigationStack {
        OrderSourceManagementView(
            store: {
                var state = OrderSourceManagementFeature.State()
                state.$catalog.withLock {
                    $0.orderSourceInfos = []
                }
                state.hasLoadFailed = true
                state.hasLoaded = true
                return Store(initialState: state) {
                    OrderSourceManagementFeature()
                }
            }()
        )
    }
}
