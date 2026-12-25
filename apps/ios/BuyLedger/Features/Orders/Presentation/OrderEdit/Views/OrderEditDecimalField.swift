//
//  OrderEditDecimalField.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import LeoKit
import SwiftUI

/// 隨動態字級調整版面的整數金額輸入欄
struct OrderEditDecimalField: View {

    // MARK: - Properties

    /// 目前的動態字級
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 對應的表單焦點欄位
    private let field: OrderEditViewState.FocusedField

    /// 表單共用的鍵盤焦點綁定
    private let focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding

    /// UI 測試定位用的識別碼，未指定時沿用空值
    private let identifier: String?

    /// 欄位的本地化標題
    private let title: LocalizedStringResource

    /// 金額的雙向綁定；金額讀不懂時為 `nil`，不提供編輯
    private let value: Binding<Decimal>?

    // MARK: - Init

    /// 建立與表單共用焦點的整數金額欄位
    ///
    /// - Parameters:
    ///   - title: 欄位的本地化標題
    ///   - value: 金額的雙向綁定；金額讀不懂時為 `nil`
    ///   - field: 對應的焦點欄位
    ///   - focusedField: 表單共用的焦點綁定
    ///   - identifier: UI 測試使用的識別碼
    init(
        title: LocalizedStringResource,
        value: Binding<Decimal>?,
        field: OrderEditViewState.FocusedField,
        focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding,
        identifier: String? = nil
    ) {
        self.title = title
        self.value = value
        self.field = field
        self.focusedField = focusedField
        self.identifier = identifier
    }

    // MARK: - Body

    /// 組合區段或元件的內容
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
                    fieldTitle

                    amountContent
                }
            } else {
                HStack(alignment: .center, spacing: LKSpacing.spacing8) {
                    fieldTitle

                    amountContent
                }
            }
        }
    }
}

// MARK: - Private Views

private extension OrderEditDecimalField {

    /// 長標題換行並撐高整列
    var fieldTitle: some View {
        Text(title)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 整數數值輸入欄；金額讀不懂時改為不能編輯的「—」
    @ViewBuilder
    var amountContent: some View {
        if let value {
            numberField(value: value)
        } else {
            OrderEditUnreadableValue(label: Text(title))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .frame(minHeight: LKSize.tapMinIos)
        }
    }

    /// 整數數值輸入，保留鍵盤、對齊、焦點與命中區
    ///
    /// - Parameter value: 金額的雙向綁定
    /// - Returns: 數字輸入欄
    func numberField(value: Binding<Decimal>) -> some View {
        BLNumberField(
            value: value,
            format: .number.precision(.fractionLength(0)).grouping(.never),
            focus: focusedField,
            equals: field
        )
        .frame(maxWidth: .infinity, alignment: .trailing)
        .frame(minHeight: LKSize.tapMinIos)
        .multilineTextAlignment(.trailing)
        .monospacedDigit()
        .labelsHidden()
        .keyboardType(.numberPad)
        .contentShape(.rect)
        .accessibilityIdentifier(identifier ?? "")
    }
}

// MARK: - Preview

#Preview {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    Form {
        OrderEditDecimalField(
            title: "orders.edit.label.customerPayment",
            value: .constant(1000),
            field: .chargedAmount,
            focusedField: $focusedField,
            identifier: BLAccessibilityID.OrderEdit.chargedAmountField
        )
    }
}
