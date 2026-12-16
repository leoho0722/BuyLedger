//
//  OrderEditStatusSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import SwiftUI

/// 訂單狀態、幣別、付款方式與對帳狀態區段
struct OrderEditStatusSection: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<OrderEditFeature>

    // MARK: - Body

    /// 「狀態與幣別」區段，內容為狀態選單與幣別、付款方式，以及符合條件時顯示的對帳狀態選擇列
    var body: some View {
        Section("orders.edit.label.statusCurrency") {
            fields
        }
    }
}

// MARK: - Private Views

private extension OrderEditStatusSection {

    /// 狀態選單與付款相關選擇列
    @ViewBuilder
    var fields: some View {
        Picker("orders.list.label.status", selection: $store.draft.status) {
            ForEach(store.availableStatuses) {
                Text($0.title)
                    .tag($0)
            }
        }

        currencyPickerRow

        paymentMethodPickerRow

        if store.shouldShowReconciliationStatusRow {
            reconciliationStatusPickerRow
        }
    }

    /// 幣別的選擇器入口，顯示目前幣別的名稱，無障礙值為 ISO 幣別代碼
    var currencyPickerRow: some View {
        OrderEditSelectionRow(
            title: "orders.edit.label.currency",
            identifier: BLAccessibilityID.OrderEdit.currencyRow
        ) {
            pickerStore.send(.view(.currencyPickerTapped))
        } value: {
            Text(store.draft.currency.rawValue, format: .currencyName(locale: locale))
        }
        // 幣別代碼放在 `accessibilityValue`，UI 測試從 `element.value` 讀取
        .accessibilityValue(store.draft.currency.rawValue)
    }

    /// 付款方式的選擇器入口，沒有訂單來源時停用；已存的付款方式照原樣顯示，空白時依能否點選提示先選訂單來源或請選擇
    var paymentMethodPickerRow: some View {
        OrderEditSelectionRow(
            title: "orders.list.label.paymentMethod",
            identifier: BLAccessibilityID.OrderEdit.paymentRow,
            isEnabled: store.isPaymentMethodSelectable
        ) {
            pickerStore.send(.view(.paymentMethodPickerTapped))
        } value: {
            Group {
                if !store.draft.paymentMethod.isEmpty {
                    Text(verbatim: store.draft.paymentMethod)
                } else if store.isPaymentMethodSelectable {
                    Text("orders.edit.label.pleaseSelect")
                } else {
                    Text("orders.edit.label.selectOrderSourceFirst")
                }
            }
        }
    }

    /// 對帳狀態的選擇器入口，未選取時顯示提示文字
    var reconciliationStatusPickerRow: some View {
        OrderEditSelectionRow(
            title: "orders.edit.label.reconciliationStatus",
            identifier: BLAccessibilityID.OrderEdit.reconciliationRow
        ) {
            pickerStore.send(.view(.reconciliationStatusPickerTapped))
        } value: {
            Group {
                if store.draft.reconciliationStatus.isEmpty {
                    Text("orders.edit.label.reconciliationStatus2")
                } else {
                    Text(verbatim: store.draft.reconciliationStatus)
                }
            }
        }
    }
}

// MARK: - Private Method

private extension OrderEditStatusSection {

    /// 只負責選項清單、選擇器路由與選取請求的子 store
    var pickerStore: StoreOf<OrderEditPickersFeature> {
        store.scope(\.pickers, action: \.pickers)
    }
}

// MARK: - Preview

#Preview {
    if let id = UUID(uuidString: "00000000-0000-0000-0000-000000000000") {
        Form {
            OrderEditStatusSection(
                store: Store(
                    initialState: OrderEditFeature.State(
                        id: id,
                        currentDate: Date(timeIntervalSince1970: 0)
                    )
                ) {
                    OrderEditFeature()
                }
            )
        }
    }
}
