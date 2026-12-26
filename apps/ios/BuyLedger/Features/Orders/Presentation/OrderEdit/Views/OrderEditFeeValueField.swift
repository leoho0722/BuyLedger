//
//  OrderEditFeeValueField.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import LeoKit
import SwiftUI

/// 隨動態字級調整版面的費用數值輸入欄，標題是使用者建立的費用名稱
struct OrderEditFeeValueField: View {

    // MARK: - Properties

    /// 目前的動態字級
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 費用的計算方式，決定單位與小數位數：比例顯示 % 並固定兩位小數，固定金額顯示 TWD 並最多兩位小數
    let calculation: FeeCalculation

    /// 對應的表單焦點欄位
    let field: OrderEditViewState.FocusedField

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding

    /// UI 測試定位用的識別碼
    let identifier: String

    /// 費用名稱，屬於使用者資料，以原文顯示並作為輸入欄的無障礙標籤
    let title: String

    /// 費用數值的雙向綁定：比例以百分比計 (如 1.5 代表 1.5%)，固定金額以新台幣計；讀不懂時為 `nil`，不提供編輯
    let value: Binding<Decimal>?

    // MARK: - Body

    /// 組合區段或元件的內容
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
                    fieldTitle

                    valueContent
                }
            } else {
                HStack(alignment: .center, spacing: LKSpacing.spacing8) {
                    fieldTitle

                    valueContent
                }
            }
        }
    }
}

// MARK: - Private Views

private extension OrderEditFeeValueField {

    /// 長標題換行並撐高整列
    var fieldTitle: some View {
        Text(verbatim: title)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 數值與單位
    var valueContent: some View {
        HStack(spacing: LKSpacing.spacing4) {
            if let value {
                numberField(value: value)
            } else {
                OrderEditUnreadableValue(label: Text(verbatim: title))
            }

            Text(verbatim: unit)
                .foregroundStyle(LKColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .frame(minHeight: LKSize.tapMinIos)
        .contentShape(.rect)
    }

    /// 費用數值輸入欄，直接寫回呼叫端提供的綁定
    ///
    /// - Parameter value: 費用數值的雙向綁定
    /// - Returns: 數字輸入欄
    func numberField(value: Binding<Decimal>) -> some View {
        BLNumberField(
            value: value,
            format: .number.precision(fractionDigits).grouping(.never),
            focus: focusedField,
            equals: field
        )
        .multilineTextAlignment(.trailing)
        .monospacedDigit()
        .labelsHidden()
        .keyboardType(.decimalPad)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Private Method

private extension OrderEditFeeValueField {

    /// 數值的小數位數，比例固定兩位，固定金額最多兩位
    var fractionDigits: NumberFormatStyleConfiguration.Precision {
        switch calculation {
        case .rate:
            .fractionLength(2)

        case .fixedAmount:
            .fractionLength(0...2)
        }
    }

    /// 數值後方的單位，比例是百分比符號，固定金額是幣別代碼
    var unit: String {
        switch calculation {
        case .rate:
            "%"

        case .fixedAmount:
            "TWD"
        }
    }
}

// MARK: - Preview

#Preview("比例費用") {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    Form {
        OrderEditFeeValueField(
            calculation: .rate,
            field: .feeValue(name: "平台手續費"),
            focusedField: $focusedField,
            identifier: BLAccessibilityID.OrderEdit.feeValueField("平台手續費"),
            title: "平台手續費",
            value: .constant(1.5)
        )
    }
}

#Preview("固定金額費用") {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    Form {
        OrderEditFeeValueField(
            calculation: .fixedAmount,
            field: .feeValue(name: "包材費"),
            focusedField: $focusedField,
            identifier: BLAccessibilityID.OrderEdit.feeValueField("包材費"),
            title: "包材費",
            value: .constant(30)
        )
    }
}
