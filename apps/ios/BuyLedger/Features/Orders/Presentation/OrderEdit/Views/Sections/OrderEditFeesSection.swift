//
//  OrderEditFeesSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import SwiftUI

/// 訂單來源與付款方式帶入的費用區段，沒有這類費用時整個區段不顯示
struct OrderEditFeesSection: View {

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
        if !editor.form.sourceFees.isEmpty {
            Section {
                feeRows
            } header: {
                sectionHeader
            } footer: {
                sectionFooter
            }
        }
    }
}

// MARK: - Private Views

private extension OrderEditFeesSection {

    /// 訂單來源與付款方式帶入的費用，每筆可改數值、向左滑動刪除
    var feeRows: some View {
        ForEach(editor.form.sourceFees, id: \.name) { fee in
            OrderEditFeeRow(
                fee: fee,
                value: bindings.number(for: .feeValue(name: fee.name)),
                send: send,
                focusedField: focusedField
            )
        }
    }

    /// 手續費區段標題
    var sectionHeader: some View {
        Text("orders.edit.label.feesSection")
    }

    /// 百分比輸入方式與有效範圍說明，區段內沒有比例費用時不顯示
    @ViewBuilder
    var sectionFooter: some View {
        if editor.flags.hasSourceFeeRate {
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
        editor.form.sourceFees = [
            OrderEditFee(name: "平台手續費", calculation: .rate, value: 5),
        ]
        editor.flags.hasSourceFeeRate = true
        return editor
    }()
    let host = OrderEditStoreFactory.Handle(fixed: .makeSample(editor: editor)).host

    Form {
        OrderEditFeesSection(
            editor: editor,
            bindings: OrderEditBindings(host: host, editor: editor),
            send: { _ in },
            focusedField: $focusedField
        )
    }
}

#endif
