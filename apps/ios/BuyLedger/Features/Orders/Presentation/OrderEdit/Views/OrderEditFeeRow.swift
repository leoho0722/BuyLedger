//
//  OrderEditFeeRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 手續費區與其他成本區共用的費用列：費用名稱、數值輸入欄，向左滑動可刪除
struct OrderEditFeeRow: View {

    // MARK: - Properties

    /// 這一列呈現的費用
    let fee: OrderEditFee

    /// 費用數值的雙向綁定；讀不懂時為 `nil`
    let value: Binding<Decimal>?

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding

    // MARK: - Body

    /// 依計算方式顯示比例或金額輸入欄，以費用名稱組成列的識別碼
    var body: some View {
        valueField
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.feeRow(fee.name))
            // 不允許滑到底直接刪除，避免誤刪來源帶入的費用；重選同一個來源不會帶回
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                deleteButton
            }
    }
}

// MARK: - Private Views

private extension OrderEditFeeRow {

    /// 比例費用輸入百分比，固定金額輸入新台幣金額
    var valueField: some View {
        OrderEditFeeValueField(
            calculation: fee.calculation,
            field: .feeValue(name: fee.name),
            focusedField: focusedField,
            identifier: BLAccessibilityID.OrderEdit.feeValueField(fee.name),
            title: fee.name,
            value: value
        )
    }

    /// 刪除這筆費用的按鈕，名稱是使用者資料，以無障礙值讀出
    var deleteButton: some View {
        Button(role: .destructive) {
            send(SharedPresentation.orderedit.OrderEditIntent.FeeDeleted(name: fee.name))
        } label: {
            Label("common.action.button.delete", systemImage: "trash")
        }
        .accessibilityValue(Text(verbatim: fee.name))
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.feeDeleteButton(fee.name))
    }
}

// MARK: - Preview

#Preview {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    List {
        OrderEditFeeRow(
            fee: OrderEditFee(name: "平台手續費", calculation: .rate, value: 5),
            value: .constant(5),
            send: { _ in },
            focusedField: $focusedField
        )
    }
}
