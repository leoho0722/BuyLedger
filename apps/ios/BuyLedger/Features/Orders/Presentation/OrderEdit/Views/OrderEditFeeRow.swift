//
//  OrderEditFeeRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import ComposableArchitecture
import SwiftUI

/// 手續費區與其他成本區共用的費用列：費用名稱、數值輸入欄，向左滑動可刪除
struct OrderEditFeeRow: View {

    // MARK: - Properties

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<OrderEditFeature>

    /// 這一列呈現的費用
    let entry: OrderFeeEntry

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditFeature.State.Field?>.Binding

    // MARK: - Body

    /// 依計算方式顯示比例或金額輸入欄，以費用名稱組成列的識別碼
    var body: some View {
        valueField
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.feeRow(entry.name))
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
            calculation: entry.calculation,
            field: .feeValue(name: entry.name),
            focusedField: focusedField,
            identifier: BLAccessibilityID.OrderEdit.feeValueField(entry.name),
            title: entry.name,
            value: valueBinding
        )
    }

    /// 刪除這筆費用的按鈕，名稱是使用者資料，以無障礙值讀出
    var deleteButton: some View {
        Button(role: .destructive) {
            store.send(.view(.feeDeleted(entry.name)))
        } label: {
            Label("common.action.button.delete", systemImage: "trash")
        }
        .accessibilityValue(Text(verbatim: entry.name))
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.feeDeleteButton(entry.name))
    }
}

// MARK: - Private Method

private extension OrderEditFeeRow {

    /// 數值欄顯示與寫回的數值：比例費用是百分比，固定金額是新台幣金額；讀 store 的目前狀態
    var valueBinding: Binding<Decimal> {
        Binding {
            store.state.feeInputValue(named: entry.name)
        } set: {
            store.send(.view(.feeValueChanged(name: entry.name, value: $0)))
        }
    }
}

// MARK: - Preview

#Preview {
    @Previewable @FocusState var focusedField: OrderEditFeature.State.Field?

    if let id = UUID(uuidString: "00000000-0000-0000-0000-000000000000") {
        List {
            OrderEditFeeRow(
                store: Store(
                    initialState: OrderEditFeature.State(
                        id: id,
                        currentDate: Date(timeIntervalSince1970: 0)
                    )
                ) {
                    OrderEditFeature()
                },
                entry: OrderFeeEntry(
                    name: "平台手續費",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .roundUp,
                    value: 0.05,
                    origin: .orderSource
                ),
                focusedField: $focusedField
            )
        }
    }
}
