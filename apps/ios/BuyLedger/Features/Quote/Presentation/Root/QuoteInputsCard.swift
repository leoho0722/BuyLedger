//
//  QuoteInputsCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import SwiftUI

/// 報價試算的輸入卡：來源幣別選擇與各項數值輸入欄
struct QuoteInputsCard: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 來源幣別 ISO 代碼
    let currencyCode: String

    /// 數值欄位的鍵盤焦點，由宿主畫面持有
    let focus: FocusState<QuoteViewState.FocusedField?>.Binding

    /// 依數值欄取得繫結，由宿主讀目前狀態；數值讀不懂時為 `nil`
    let value: (QuoteViewState.FocusedField) -> Binding<Decimal>?

    /// 使用者點擊來源幣別列時呼叫
    let onCurrencyPickerTapped: () -> Void

    // MARK: - Body

    /// 輸入卡內容
    var body: some View {
        BLCard {
            VStack(alignment: .leading, spacing: BLSpacing.medium) {
                sectionTitle

                currencyPicker

                QuoteNumberFieldRow(
                    value: value(.itemPrice),
                    field: .itemPrice,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.principalField,
                    label: .localized("quote.calculator.label.itemPrice"),
                    precision: .upToTwoDecimals,
                    unit: .verbatim(currencyCode)
                )

                QuoteNumberFieldRow(
                    value: value(.foreignDomesticShipping),
                    field: .foreignDomesticShipping,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.localShippingField,
                    label: .localized("quote.calculator.label.localShipping"),
                    precision: .upToTwoDecimals,
                    unit: .verbatim(currencyCode)
                )

                QuoteNumberFieldRow(
                    value: value(.domesticShippingTWD),
                    field: .domesticShippingTWD,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.domesticShippingField,
                    label: .localized("quote.calculator.label.domesticShipping"),
                    precision: .wholeNumber,
                    unit: .localized("quote.calculator.label.twdItem")
                )

                QuoteNumberFieldRow(
                    value: value(.internationalShippingTWD),
                    field: .internationalShippingTWD,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.internationalShippingField,
                    label: .localized("orders.detail.label.internationalShipping"),
                    precision: .wholeNumber,
                    unit: .localized("quote.calculator.label.twdItem")
                )

                QuoteNumberFieldRow(
                    value: value(.targetMarginPercent),
                    field: .targetMarginPercent,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.targetMarginField,
                    label: .localized("quote.calculator.label.targetMargin"),
                    precision: .wholeNumber,
                    unit: .verbatim("%")
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Private Views

private extension QuoteInputsCard {

    /// 輸入卡頂端的區塊標題
    var sectionTitle: some View {
        Text("quote.calculator.label.itemInformation")
            .font(BLTypographyStyle.caption.font.weight(.semibold))
            .foregroundStyle(.blSecondaryLabel)
            .textCase(.uppercase)
    }

    /// 來源幣別選擇列
    var currencyPicker: some View {
        QuoteSelectionRow(
            title: "fx.rates.label.sourceCurrency",
            identifier: BLAccessibilityID.Quote.currencyPickerButton,
            action: onCurrencyPickerTapped
        ) {
            Text(currencyCode, format: .currencyName(locale: locale))
        }
        .accessibilityValue(currencyCode)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("輸入卡") {
    @Previewable @FocusState var focusedField: QuoteViewState.FocusedField?
    let viewState = QuoteViewState.sample

    QuoteInputsCard(
        currencyCode: viewState.fromCurrencyCode,
        focus: $focusedField,
        value: { field in
            viewState.value(of: field).map { .constant($0) }
        },
        onCurrencyPickerTapped: {
        }
    )
    .padding()
}

#endif
