//
//  PaymentMethodManagementPresentations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import SwiftUI

/// 付款方式管理的表單與提示，由 `MoreView` 的分欄層掛載
///
/// - Note: 掛在分欄層而非詳情欄內，因為詳情欄內的呈現在分欄收合或展開時會被系統重新呈現，確認框與表單狀態會失效
struct PaymentMethodManagementPresentations: View {

    // MARK: - Properties

    /// 付款方式管理的子 store，表單與提示的狀態由其 `destination` 與 `notice` 持有
    @Bindable var store: StoreOf<PaymentMethodManagementFeature>

    // MARK: - Body

    /// 不佔版面的宿主，只承載表單與提示的呈現
    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .sheet(
                item: $store.scope(\.destination?.add, action: \.destination.add),
                onDismiss: sendFormSheetDismissed
            ) {
                LookupAddFormSheet(store: $0, kind: .paymentMethod)
            }
            .sheet(
                item: $store.scope(
                    \.destination?.editPaymentMethod,
                    action: \.destination.editPaymentMethod
                ),
                onDismiss: sendFormSheetDismissed
            ) {
                PaymentMethodEditFormSheet(
                    store: $0,
                    namePlaceholder: LookupCatalogKind.paymentMethod.nameFieldPlaceholder
                )
            }
            .alert($store.scope(\.destination?.alert, action: \.destination.alert))
            .alert($store.scope(\.notice, action: \.notice))
    }
}

// MARK: - Private Method

private extension PaymentMethodManagementPresentations {

    /// 通知 Feature 表單 sheet 的關閉動畫已結束，讓暫存的提示接著顯示
    func sendFormSheetDismissed() {
        store.send(.view(.formSheetDismissed))
    }
}

// MARK: - Preview

#Preview("付款方式管理的表單與提示") {
    PaymentMethodManagementPresentations(
        store: Store(initialState: PaymentMethodManagementFeature.State()) {
            PaymentMethodManagementFeature()
        }
    )
}
