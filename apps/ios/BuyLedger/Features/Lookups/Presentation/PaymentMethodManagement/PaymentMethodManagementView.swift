//
//  PaymentMethodManagementView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import SwiftUI

/// 付款方式的管理畫面，表單與提示由分欄層的 `PaymentMethodManagementPresentations` 呈現
struct PaymentMethodManagementView: View {

    // MARK: - Properties

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<PaymentMethodManagementFeature>

    // MARK: - Body

    /// 顯示付款方式清單與操作入口
    var body: some View {
        LookupItemList(
            footerText: "orders.lookup.message.paymentMethodGuide",
            hasLoadFailed: store.hasLoadFailed,
            items: store.items,
            kind: .paymentMethod,
            rowAction: .edit
        ) {
            LookupItemRow(classification: store.state.classification(for: $0), name: $0)
        } onDelete: {
            store.send(.view(.deleteButtonTapped(name: $0)))
        } onEdit: {
            store.send(.view(.editButtonTapped(name: $0)))
        }
        .task {
            // task-finish-exempt: 讀取完整目錄但只採用付款方式的項目，以 `hasLoaded` 擋重讀，離開時取消後下次進入會重讀，不影響共用目錄的載入旗標
            await store.send(.view(.task)).finish()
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
            store.send(.view(.addButtonTapped))
        } label: {
            // icon-only 只留 +，完整標題留作無障礙標籤、新增流程標題仍顯示於 sheet
            Label(LookupCatalogKind.paymentMethod.addButtonTitle, systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.addButton)
    }
}

// MARK: - Preview

#Preview("付款方式管理") {
    NavigationStack {
        PaymentMethodManagementView(
            store: {
                var state = PaymentMethodManagementFeature.State()
                state.$catalog.withLock {
                    $0.paymentMethods = [
                        PaymentMethodInfo(
                            name: "信用卡",
                            isCardless: false,
                            isBankTransfer: false,
                            isCashOnDelivery: false
                        ),
                        PaymentMethodInfo(
                            name: "無卡分期",
                            isCardless: true,
                            isBankTransfer: false,
                            isCashOnDelivery: false
                        ),
                        PaymentMethodInfo(
                            name: "銀行匯款",
                            isCardless: false,
                            isBankTransfer: true,
                            isCashOnDelivery: false
                        ),
                        PaymentMethodInfo(
                            name: "貨到付款",
                            isCardless: false,
                            isBankTransfer: false,
                            isCashOnDelivery: true
                        ),
                    ]
                }
                state.hasLoaded = true
                return Store(initialState: state) {
                    PaymentMethodManagementFeature()
                }
            }()
        )
    }
}
