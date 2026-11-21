//
//  FeeItemManagementPresentations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import SwiftUI

/// 費用項目管理的表單與提示，由 `MoreView` 的分欄層掛載
///
/// - Note: 掛在分欄層而非詳情欄內，因為詳情欄內的呈現在分欄收合或展開時會被系統重新呈現，確認框與表單狀態會失效
struct FeeItemManagementPresentations: View {

    // MARK: - Properties

    /// 費用項目管理的子 store，表單與提示的狀態由其 `destination` 與 `notice` 持有
    @Bindable var store: StoreOf<FeeItemManagementFeature>

    // MARK: - Body

    /// 不佔版面的宿主，只承載表單與提示的呈現
    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .sheet(
                item: $store.scope(\.destination?.add, action: \.destination.add),
                onDismiss: sendFormSheetDismissed,
                content: editFormSheet
            )
            .sheet(
                item: $store.scope(\.destination?.edit, action: \.destination.edit),
                onDismiss: sendFormSheetDismissed,
                content: editFormSheet
            )
            .alert($store.scope(\.destination?.alert, action: \.destination.alert))
            .alert($store.scope(\.notice, action: \.notice))
    }
}

// MARK: - Private Views

private extension FeeItemManagementPresentations {

    /// 費用項目的編輯表單 sheet，新增與編輯共用同一份呈現
    ///
    /// - Parameter formStore: 表單的子 store
    /// - Returns: 費用項目的編輯表單
    func editFormSheet(_ formStore: StoreOf<FeeItemEditFormFeature>) -> some View {
        FeeItemEditFormSheet(store: formStore)
    }
}

// MARK: - Private Method

private extension FeeItemManagementPresentations {

    /// 通知 Feature 表單 sheet 的關閉動畫已結束，讓暫存的提示接著顯示
    func sendFormSheetDismissed() {
        store.send(.view(.formSheetDismissed))
    }
}

// MARK: - Preview

#Preview("費用項目管理的表單與提示") {
    FeeItemManagementPresentations(
        store: Store(initialState: FeeItemManagementFeature.State()) {
            FeeItemManagementFeature()
        }
    )
}
