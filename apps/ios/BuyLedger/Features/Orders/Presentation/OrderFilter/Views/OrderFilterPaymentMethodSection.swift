//
//  OrderFilterPaymentMethodSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import SwiftUI

/// 篩選表單的付款方式選單列，選項不受類別搜尋影響
struct OrderFilterPaymentMethodSection: View {

    // MARK: - Properties

    /// 暫存的付款方式；`nil` 代表全部
    @Binding var paymentMethod: String?

    /// 可以選的付款方式
    let availablePaymentMethods: [String]

    // MARK: - Body

    /// 完整付款方式選單與目前暫存值
    var body: some View {
        Menu {
            paymentMethodPicker
        } label: {
            menuLabel
        }
        .buttonStyle(.plain)
        .menuOrder(.fixed)
        .accessibilityIdentifier(BLAccessibilityID.Orders.filterPaymentMethodMenuButton)
    }
}

// MARK: - Private Views

private extension OrderFilterPaymentMethodSection {

    /// 全部與可用付款方式以原生單選語意標記暫存值
    var paymentMethodPicker: some View {
        Picker(selection: $paymentMethod) {
            Text("common.action.label.all")
                .tag(nil as String?)
                .accessibilityIdentifier(BLAccessibilityID.Orders.filterPaymentMethodAllOption)
                .accessibilityAddTraits(paymentMethod == nil ? .isSelected : [])

            ForEach(availablePaymentMethods, id: \.self) {
                Text($0)
                    .tag(Optional($0))
                    .accessibilityIdentifier(BLAccessibilityID.Orders.filterPaymentMethodOption($0))
                    .accessibilityAddTraits(paymentMethod == $0 ? .isSelected : [])
            }
        } label: {
            Text("orders.list.label.paymentMethod")
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }

    /// 付款方式標題與目前的暫存值
    var menuLabel: some View {
        OrderFilterMenuLabel(systemImage: "creditcard", title: "orders.list.label.paymentMethod") {
            paymentMethodValue
        }
    }

    /// 付款方式名稱保持原文，未選取時使用本地化的全部
    @ViewBuilder
    var paymentMethodValue: some View {
        if let paymentMethod {
            Text(paymentMethod)
        } else {
            Text("common.action.label.all")
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("付款方式選單") {
    List {
        OrderFilterPaymentMethodSection(
            paymentMethod: .constant("銀行轉帳"),
            availablePaymentMethods: OrderFilterPreviewFixtures.paymentMethods
        )
    }
}

#endif
