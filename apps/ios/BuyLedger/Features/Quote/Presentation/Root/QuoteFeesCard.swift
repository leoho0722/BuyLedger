//
//  QuoteFeesCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import SwiftUI

/// 報價試算的費用卡：訂單來源與付款方式選擇列，以及由它們帶入、可修改與刪除的費用清單
struct QuoteFeesCard: View {

    // MARK: - Properties

    /// 目前套用的費用清單
    let fees: [QuoteFeeItem]

    /// 依數值欄取得繫結，由宿主讀目前狀態；數值讀不懂時為 `nil`
    let value: (QuoteViewState.FocusedField) -> Binding<Decimal>?

    /// 數值欄位的鍵盤焦點，由宿主畫面持有
    let focus: FocusState<QuoteViewState.FocusedField?>.Binding

    /// 付款方式是否可以選擇；要先選訂單來源
    let isPaymentMethodSelectable: Bool

    /// 使用者點擊加入費用時呼叫
    let onFeeAddTapped: () -> Void

    /// 使用者刪除某筆費用時呼叫，帶費用名稱
    let onFeeDeleted: (String) -> Void

    /// 使用者點擊訂單來源列時呼叫
    let onOrderSourceTapped: () -> Void

    /// 使用者點擊付款方式列時呼叫
    let onPaymentMethodTapped: () -> Void

    /// 選定的訂單來源名稱；空字串代表尚未選擇
    let orderSource: String

    /// 選定的付款方式名稱；空字串代表尚未選擇
    let paymentMethod: String

    // MARK: - Body

    /// 費用卡內容
    var body: some View {
        BLCard {
            VStack(alignment: .leading, spacing: BLSpacing.medium) {
                sectionTitle

                orderSourceRow

                paymentMethodRow

                ForEach(fees) {
                    feeRow(for: $0)
                }

                addFeeButton
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Private Views

private extension QuoteFeesCard {

    /// 費用卡頂端的區塊標題
    var sectionTitle: some View {
        Text("quote.calculator.label.fees")
            .font(BLTypographyStyle.caption.font.weight(.semibold))
            .foregroundStyle(.blSecondaryLabel)
            .textCase(.uppercase)
    }

    /// 訂單來源選擇列，尚未選擇時顯示請選擇
    var orderSourceRow: some View {
        QuoteSelectionRow(
            title: "orders.detail.label.orderSource",
            identifier: BLAccessibilityID.Quote.orderSourceRow,
            action: onOrderSourceTapped
        ) {
            if orderSource.isEmpty {
                Text("quote.calculator.label.pleaseSelect")
            } else {
                Text(verbatim: orderSource)
            }
        }
    }

    /// 付款方式選擇列，沒有訂單來源時停用並提示先選訂單來源，尚未選擇時顯示請選擇
    var paymentMethodRow: some View {
        QuoteSelectionRow(
            title: "orders.list.label.paymentMethod",
            identifier: BLAccessibilityID.Quote.paymentMethodRow,
            isEnabled: isPaymentMethodSelectable,
            action: onPaymentMethodTapped
        ) {
            if !isPaymentMethodSelectable {
                Text("quote.calculator.label.selectOrderSourceFirst")
            } else if paymentMethod.isEmpty {
                Text("quote.calculator.label.pleaseSelect")
            } else {
                Text(verbatim: paymentMethod)
            }
        }
    }

    /// 組出一筆費用的列
    ///
    /// - Parameter fee: 要呈現的費用
    /// - Returns: 含數值輸入框與刪除鈕的費用列
    func feeRow(for fee: QuoteFeeItem) -> some View {
        QuoteFeeRow(
            value: value(.feeValue(name: fee.name)),
            fee: fee,
            focus: focus,
            onDelete: {
                onFeeDeleted(fee.name)
            }
        )
    }

    /// 從主檔加入尚未在清單的費用項目
    var addFeeButton: some View {
        Button(action: onFeeAddTapped) {
            Label("orders.lookup.label.addFee", systemImage: "plus")
                .labelStyle(.titleAndIcon)
                .font(BLTypographyStyle.subhead.font.weight(.semibold))
                .foregroundStyle(.blAccent)
                .frame(maxWidth: .infinity, minHeight: BLHitTarget.minimum, alignment: .leading)
                .contentShape(.rect)
        }
        .accessibilityIdentifier(BLAccessibilityID.Quote.addFeeButton)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("費用卡") {
    @Previewable @FocusState var focusedField: QuoteViewState.FocusedField?
    let viewState = QuoteViewState.sample

    QuoteFeesCard(
        fees: viewState.fees,
        value: { field in
            viewState.value(of: field).map { .constant($0) }
        },
        focus: $focusedField,
        isPaymentMethodSelectable: viewState.isPaymentMethodSelectable,
        onFeeAddTapped: {
        },
        onFeeDeleted: { _ in
        },
        onOrderSourceTapped: {
        },
        onPaymentMethodTapped: {
        },
        orderSource: viewState.orderSource,
        paymentMethod: viewState.paymentMethod
    )
    .padding()
}

#endif

#Preview("費用卡未選訂單來源") {
    @Previewable @FocusState var focusedField: QuoteViewState.FocusedField?

    QuoteFeesCard(
        fees: [],
        value: { _ in nil },
        focus: $focusedField,
        isPaymentMethodSelectable: false,
        onFeeAddTapped: {
        },
        onFeeDeleted: { _ in
        },
        onOrderSourceTapped: {
        },
        onPaymentMethodTapped: {
        },
        orderSource: "",
        paymentMethod: ""
    )
    .padding()
}
