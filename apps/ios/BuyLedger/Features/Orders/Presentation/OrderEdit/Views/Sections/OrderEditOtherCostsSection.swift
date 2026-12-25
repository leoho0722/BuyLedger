//
//  OrderEditOtherCostsSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 手動加入或自動帶入的其他成本區段，可從費用項目主檔加入尚未在訂單上的項目
struct OrderEditOtherCostsSection: View {

    // MARK: - Properties

    /// 表單目前顯示的內容
    let editor: OrderEditEditor

    /// 輸入元件的綁定
    let bindings: OrderEditBindings

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding

    // MARK: - Body

    /// 組合區段或元件的內容
    var body: some View {
        Section {
            otherCostRows

            addOtherCostButton
        } header: {
            sectionHeader
        } footer: {
            sectionFooter
        }
    }
}

// MARK: - Private Views

private extension OrderEditOtherCostsSection {

    /// 來源為其他的費用，每筆可改數值、向左滑動刪除
    var otherCostRows: some View {
        ForEach(editor.form.otherFees, id: \.name) { fee in
            OrderEditFeeRow(
                fee: fee,
                value: bindings.number(for: .feeValue(name: fee.name)),
                send: send,
                focusedField: focusedField
            )
        }
    }

    /// 開啟費用項目選擇器，加入主檔中尚未在訂單上的項目
    var addOtherCostButton: some View {
        Button {
            send(SharedPresentation.orderedit.OrderEditIntent.PickerOpened(picker: .FEE_ITEM))
        } label: {
            Label("orders.lookup.label.addFee", systemImage: "plus.circle.fill")
        }
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.addOtherCostButton)
    }

    /// 其他成本區段標題
    var sectionHeader: some View {
        Text("orders.edit.label.otherCostsSection")
    }

    /// 百分比輸入方式與有效範圍說明，區段內沒有比例費用時不顯示
    @ViewBuilder
    var sectionFooter: some View {
        if editor.flags.hasOtherFeeRate {
            OrderEditFeeRateNotice()
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    let editor: OrderEditEditor = {
        var editor = OrderEditEditor.sample
        editor.form.otherFees = [
            OrderEditFee(name: "包材費", calculation: .fixedAmount, value: 30),
        ]
        return editor
    }()
    let host = OrderEditStoreFactory.Handle(fixed: .makeSample(editor: editor)).host

    Form {
        OrderEditOtherCostsSection(
            editor: editor,
            bindings: OrderEditBindings(host: host, editor: editor),
            send: { _ in },
            focusedField: $focusedField
        )
    }
}

#endif
