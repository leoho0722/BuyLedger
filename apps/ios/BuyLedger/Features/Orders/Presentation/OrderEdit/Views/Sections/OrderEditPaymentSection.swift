//
//  OrderEditPaymentSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import LeoKit
import SwiftUI

/// 客戶實付與無卡折抵、補款的收款金額區段
struct OrderEditPaymentSection: View {

    // MARK: - Properties

    /// 表單目前顯示的內容
    let editor: OrderEditEditor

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
        } footer: {
            sectionFooter
        }
    }
}

// MARK: - Private Views

private extension OrderEditPaymentSection {

    /// 客戶實付與付款方式需要的折抵、補款欄位
    @ViewBuilder
    var fields: some View {
        OrderEditDecimalField(
            title: "orders.edit.label.customerPayment",
            value: bindings.number(for: .chargedAmount),
            field: .chargedAmount,
            focusedField: focusedField,
            identifier: BLAccessibilityID.OrderEdit.chargedAmountField
        )

        if editor.flags.isCardless {
            OrderEditDecimalField(
                title: "orders.detail.label.cardlessDeduction",
                value: bindings.number(for: .cardlessDeduction),
                field: .cardlessDeduction,
                focusedField: focusedField,
                identifier: BLAccessibilityID.OrderEdit.cardlessDeductionField
            )

            OrderEditDecimalField(
                title: "orders.detail.label.cardlessTopup",
                value: bindings.number(for: .cardlessSupplement),
                field: .cardlessSupplement,
                focusedField: focusedField,
                identifier: BLAccessibilityID.OrderEdit.cardlessSupplementField
            )
        }
    }

    /// 收款金額的幣別標題
    var sectionHeader: some View {
        Text("orders.edit.label.receivedAmountNt")
    }

    /// 無卡付款時的計算方式說明，折抵超額時在其下方加紅字檢核訊息
    @ViewBuilder
    var sectionFooter: some View {
        if editor.flags.isCardless {
            VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
                Text("orders.edit.message.onlyCardlessPayment")
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
                    .accessibilityIdentifier(BLAccessibilityID.OrderEdit.cardlessPaymentNote)

                if editor.flags.isCardlessDeductionExceeded {
                    Text("orders.edit.message.cardlessDeductionCannot")
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.dangerInk)
                        .accessibilityIdentifier(
                            BLAccessibilityID.OrderEdit.cardlessDeductionExceededMessage
                        )
                }
            }
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    let host = OrderEditStoreFactory.Handle(fixed: .sample).host

    Form {
        OrderEditPaymentSection(
            editor: .sample,
            bindings: OrderEditBindings(host: host, editor: .sample),
            focusedField: $focusedField
        )
    }
}

#endif
