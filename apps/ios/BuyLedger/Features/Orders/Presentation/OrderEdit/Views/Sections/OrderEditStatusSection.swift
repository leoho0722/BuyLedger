//
//  OrderEditStatusSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 訂單狀態、幣別、付款方式與對帳狀態區段
struct OrderEditStatusSection: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 表單目前顯示的內容
    let editor: OrderEditEditor

    /// 輸入元件的綁定
    let bindings: OrderEditBindings

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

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
        Picker("orders.list.label.status", selection: bindings.status) {
            ForEach(editor.options.statuses) {
                Text($0.title)
                    .tag($0)
            }
        }

        currencyPickerRow

        paymentMethodPickerRow

        if editor.flags.showsReconciliationStatus {
            reconciliationStatusPickerRow
        }
    }

    /// 幣別的選擇器入口，顯示目前幣別的名稱，無障礙值為 ISO 幣別代碼
    var currencyPickerRow: some View {
        OrderEditSelectionRow(
            title: "orders.edit.label.currency",
            identifier: BLAccessibilityID.OrderEdit.currencyRow
        ) {
            send(SharedPresentation.orderedit.OrderEditIntent.PickerOpened(picker: .CURRENCY))
        } value: {
            Text(editor.form.currencyCode, format: .currencyName(locale: locale))
        }
        // 幣別代碼放在 `accessibilityValue`，UI 測試從 `element.value` 讀取
        .accessibilityValue(editor.form.currencyCode)
    }

    /// 付款方式的選擇器入口，沒有訂單來源時停用；已存的付款方式照原樣顯示，空白時依能否點選提示先選訂單來源或請選擇
    var paymentMethodPickerRow: some View {
        OrderEditSelectionRow(
            title: "orders.list.label.paymentMethod",
            identifier: BLAccessibilityID.OrderEdit.paymentRow,
            isEnabled: editor.flags.isPaymentMethodSelectable
        ) {
            send(SharedPresentation.orderedit.OrderEditIntent.PickerOpened(picker: .PAYMENT_METHOD))
        } value: {
            Group {
                if !editor.form.paymentMethod.isEmpty {
                    Text(verbatim: editor.form.paymentMethod)
                } else if editor.flags.isPaymentMethodSelectable {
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
            send(
                SharedPresentation.orderedit.OrderEditIntent.PickerOpened(
                    picker: .RECONCILIATION_STATUS
                )
            )
        } value: {
            Group {
                if editor.form.reconciliationStatus.isEmpty {
                    Text("orders.edit.label.reconciliationStatus2")
                } else {
                    Text(verbatim: editor.form.reconciliationStatus)
                }
            }
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    let host = OrderEditStoreFactory.Handle(fixed: .sample).host

    Form {
        OrderEditStatusSection(
            editor: .sample,
            bindings: OrderEditBindings(host: host, editor: .sample),
            send: { _ in }
        )
    }
}

#endif
