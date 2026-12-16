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
    let feeEntries: [OrderFeeEntry]

    /// 依費用名稱取得數值欄的繫結，由宿主讀目前狀態；比例費用是百分比，固定金額是新台幣金額
    let feeValue: (String) -> Binding<Decimal>

    /// 數值欄位的鍵盤焦點，由宿主畫面持有
    let focus: FocusState<QuoteFeature.State.Field?>.Binding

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

                ForEach(feeEntries, id: \.name) {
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
    /// - Parameter entry: 要呈現的費用
    /// - Returns: 含數值輸入框與刪除鈕的費用列
    func feeRow(for entry: OrderFeeEntry) -> some View {
        QuoteFeeRow(
            value: feeValue(entry.name),
            entry: entry,
            focus: focus,
            onDelete: {
                onFeeDeleted(entry.name)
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

#Preview("費用卡") {
    @Previewable @FocusState var focusedField: QuoteFeature.State.Field?

    QuoteFeesCard(
        feeEntries: [
            OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: 0.0275,
                origin: .paymentMethod
            ),
            OrderFeeEntry(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: 30,
                origin: .other
            ),
        ],
        feeValue: {
            $0 == "包材費" ? .constant(30) : .constant(2.75)
        },
        focus: $focusedField,
        isPaymentMethodSelectable: true,
        onFeeAddTapped: {
        },
        onFeeDeleted: { _ in
        },
        onOrderSourceTapped: {
        },
        onPaymentMethodTapped: {
        },
        orderSource: "蝦皮",
        paymentMethod: "信用卡"
    )
    .padding()
}

#Preview("費用卡未選訂單來源") {
    @Previewable @FocusState var focusedField: QuoteFeature.State.Field?

    QuoteFeesCard(
        feeEntries: [],
        feeValue: { _ in
            .constant(0)
        },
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
