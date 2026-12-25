//
//  QuoteNumberFieldRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import LeoKit
import SwiftUI

/// 報價試算的數值輸入列：欄位名稱、數值輸入框與單位，無障礙字級時改為上下堆疊排列
struct QuoteNumberFieldRow: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時解除單位的單行限制並改為堆疊排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 數值輸入框的寬度，隨 Dynamic Type 縮放
    @ScaledMetric private var inputFieldWidth: CGFloat = 120

    /// 單位欄位的最小寬度，隨 Dynamic Type 縮放
    @ScaledMetric private var unitMinWidth: CGFloat = 60

    /// 雙向繫結的數值；數值讀不懂時為 `nil`，顯示「—」且不提供編輯
    let value: Binding<Decimal>?

    /// 此輸入列對應的焦點欄位
    let field: QuoteViewState.FocusedField

    /// 數值欄位的鍵盤焦點，由宿主畫面持有
    let focus: FocusState<QuoteViewState.FocusedField?>.Binding

    /// UI 測試定位用的識別碼
    let identifier: String

    /// 欄位名稱
    let label: Caption

    /// 輸入框接受的小數位數
    let precision: Precision

    /// 顯示在輸入框右側的單位
    let unit: Caption

    // MARK: - Body

    /// 欄位名稱與輸入框加單位的排列
    var body: some View {
        layout {
            fieldLabel

            inputRow
        }
    }
}

// MARK: - Private Views

private extension QuoteNumberFieldRow {

    /// 欄位名稱，無障礙字級時完整換行不裁切
    var fieldLabel: some View {
        label.text
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .font(LKFont.subhead)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 輸入框與單位的橫排，無障礙字級時輸入框隨容器彈性調整寬度
    var inputRow: some View {
        HStack(spacing: LKSpacing.spacing8) {
            inputField

            unitLabel
        }
    }

    /// 數值輸入框，保留鍵盤類型、小數精度與焦點狀態；無障礙字級時填滿可用寬度
    var inputField: some View {
        valueContent
            .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : inputFieldWidth)
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .keyboardType(precision.keyboardType)
            .accessibilityIdentifier(identifier)
    }

    /// 數字輸入欄；數值讀不懂時改為不能編輯的「—」
    @ViewBuilder
    var valueContent: some View {
        if let value {
            numberField(value: value)
        } else {
            unreadableValue
        }
    }

    /// 數值讀不懂時顯示的「—」，沿用欄位名稱當無障礙名稱
    @ViewBuilder
    var unreadableValue: some View {
        let placeholder = OptionalPlaceholderFormatStyle(Decimal.FormatStyle.number).format(nil)
        Text(verbatim: placeholder)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityLabel(label.text)
            .accessibilityValue(Text(verbatim: placeholder))
    }

    /// 以欄位名稱當無障礙名稱的數字輸入欄，使用者資料的名稱沒有 catalog key，改以無障礙標籤提供
    ///
    /// - Parameter value: 雙向繫結的數值
    /// - Returns: 數字輸入欄
    @ViewBuilder
    func numberField(value: Binding<Decimal>) -> some View {
        switch label {
        case .localized(let resource):
            BLNumberField(
                resource,
                value: value,
                format: .number.precision(precision.fractionDigits).grouping(.never),
                prompt: Text(verbatim: "0"),
                focus: focus,
                equals: field
            )

        case .verbatim(let name):
            BLNumberField(
                value: value,
                format: .number.precision(precision.fractionDigits).grouping(.never),
                prompt: Text(verbatim: "0"),
                focus: focus,
                equals: field
            )
            .accessibilityLabel(Text(verbatim: name))
        }
    }

    /// 單位，無障礙字級時依內容自然展開
    var unitLabel: some View {
        unit.text
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            .frame(
                minWidth: dynamicTypeSize.isAccessibilitySize ? nil : unitMinWidth,
                alignment: .leading
            )
            .layoutPriority(dynamicTypeSize.isAccessibilitySize ? 1 : 0)
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.textSecondary)
    }
}

// MARK: - Nested Types

extension QuoteNumberFieldRow {

    /// 欄位名稱或單位的顯示文字，區分隨 App 語言翻譯的 key 與原樣顯示的文字
    enum Caption {

        /// 隨 App 語言顯示的文字
        ///
        /// - Parameter localizedStringResource: 本地化文字
        case localized(LocalizedStringResource)

        /// 原樣顯示的文字，例如幣別代碼、符號或使用者輸入的費用名稱
        ///
        /// - Parameter string: 不需本地化的文字
        case verbatim(String)

        /// 依文字來源建立顯示文字
        var text: Text {
            switch self {
            case .localized(let resource):
                Text(resource)

            case .verbatim(let string):
                Text(verbatim: string)
            }
        }
    }

    /// 輸入框接受的小數位數，決定顯示格式與鍵盤類型
    enum Precision {

        /// 只收整數，使用數字鍵盤
        case wholeNumber

        /// 最多兩位小數，使用小數鍵盤
        case upToTwoDecimals

        /// 固定顯示兩位小數，使用小數鍵盤，給百分比使用
        case exactlyTwoDecimals

        /// 顯示與解析數值時的小數位數設定
        var fractionDigits: NumberFormatStyleConfiguration.Precision {
            switch self {
            case .wholeNumber:
                .fractionLength(0)

            case .upToTwoDecimals:
                .fractionLength(0...2)

            case .exactlyTwoDecimals:
                .fractionLength(2)
            }
        }

        /// 輸入時使用的鍵盤類型
        var keyboardType: UIKeyboardType {
            switch self {
            case .wholeNumber:
                .numberPad

            case .upToTwoDecimals, .exactlyTwoDecimals:
                .decimalPad
            }
        }
    }
}

// MARK: - Private Method

private extension QuoteNumberFieldRow {

    /// 一般字級的欄位名稱與輸入框橫排，無障礙字級時上下堆疊
    var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }
}

// MARK: - Preview

#Preview("數值輸入列") {
    @Previewable @FocusState var focusedField: QuoteViewState.FocusedField?

    VStack(spacing: LKSpacing.spacing12) {
        QuoteNumberFieldRow(
            value: .constant(100_000),
            field: .itemPrice,
            focus: $focusedField,
            identifier: BLAccessibilityID.Quote.principalField,
            label: .localized("quote.calculator.label.itemPrice"),
            precision: .upToTwoDecimals,
            unit: .verbatim("KRW")
        )

        QuoteNumberFieldRow(
            value: .constant(2.75),
            field: .feeValue(name: "金流手續費"),
            focus: $focusedField,
            identifier: BLAccessibilityID.Quote.feeValueField("金流手續費"),
            label: .verbatim("金流手續費"),
            precision: .exactlyTwoDecimals,
            unit: .verbatim("%")
        )

        QuoteNumberFieldRow(
            value: nil,
            field: .targetMarginPercent,
            focus: $focusedField,
            identifier: BLAccessibilityID.Quote.targetMarginField,
            label: .localized("quote.calculator.label.targetMargin"),
            precision: .wholeNumber,
            unit: .verbatim("%")
        )
    }
    .padding()
}
