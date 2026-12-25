//
//  OrderEditCostSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import SwiftUI

/// 商品成本與三種運費的成本區段
struct OrderEditCostSection: View {

    // MARK: - Properties

    /// 輸入元件的綁定
    let bindings: OrderEditBindings

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding

    // MARK: - Body

    /// 組合區段或元件的內容
    var body: some View {
        Section {
            fields
        } header: {
            sectionHeader
        }
    }
}

// MARK: - Private Views

private extension OrderEditCostSection {

    /// 商品成本、外國國內運費、國際運費與國內運費
    @ViewBuilder
    var fields: some View {
        OrderEditDecimalField(
            title: "orders.edit.label.itemCost",
            value: bindings.number(for: .itemCost),
            field: .itemCost,
            focusedField: focusedField
        )

        OrderEditDecimalField(
            title: "orders.detail.label.foreignLocalShipping",
            value: bindings.number(for: .foreignDomesticShipping),
            field: .foreignDomesticShipping,
            focusedField: focusedField
        )

        OrderEditDecimalField(
            title: "orders.detail.label.internationalShipping",
            value: bindings.number(for: .internationalShipping),
            field: .internationalShipping,
            focusedField: focusedField
        )

        OrderEditDecimalField(
            title: "orders.detail.label.localShipping",
            value: bindings.number(for: .domesticShipping),
            field: .domesticShipping,
            focusedField: focusedField
        )
    }

    /// 成本的幣別標題
    var sectionHeader: some View {
        Text("orders.edit.label.costNt")
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    let host = OrderEditStoreFactory.Handle(fixed: .sample).host

    Form {
        OrderEditCostSection(
            bindings: OrderEditBindings(host: host, editor: .sample),
            focusedField: $focusedField
        )
    }
}

#endif
