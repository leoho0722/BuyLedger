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

    /// 國內運費 (TWD)
    @Binding var domesticShippingTWD: Decimal

    /// 來源幣別下的來源國當地運費
    @Binding var foreignDomesticShipping: Decimal

    /// 國際運費 (TWD)
    @Binding var internationalShippingTWD: Decimal

    /// 來源幣別下的商品本金
    @Binding var itemPrice: Decimal

    /// 目標毛利 %
    @Binding var targetMarginPercent: Decimal

    /// 來源幣別 ISO 代碼
    let currencyCode: String

    /// 數值欄位的鍵盤焦點，由宿主畫面持有
    let focus: FocusState<QuoteFeature.State.Field?>.Binding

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
                    value: $itemPrice,
                    field: .itemPrice,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.principalField,
                    label: .localized("quote.calculator.label.itemPrice"),
                    precision: .upToTwoDecimals,
                    unit: .verbatim(currencyCode)
                )

                QuoteNumberFieldRow(
                    value: $foreignDomesticShipping,
                    field: .foreignDomesticShipping,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.localShippingField,
                    label: .localized("quote.calculator.label.localShipping"),
                    precision: .upToTwoDecimals,
                    unit: .verbatim(currencyCode)
                )

                QuoteNumberFieldRow(
                    value: $domesticShippingTWD,
                    field: .domesticShippingTWD,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.domesticShippingField,
                    label: .localized("quote.calculator.label.domesticShipping"),
                    precision: .wholeNumber,
                    unit: .localized("quote.calculator.label.twdItem")
                )

                QuoteNumberFieldRow(
                    value: $internationalShippingTWD,
                    field: .internationalShippingTWD,
                    focus: focus,
                    identifier: BLAccessibilityID.Quote.internationalShippingField,
                    label: .localized("orders.detail.label.internationalShipping"),
                    precision: .wholeNumber,
                    unit: .localized("quote.calculator.label.twdItem")
                )

                QuoteNumberFieldRow(
                    value: $targetMarginPercent,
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

#Preview("輸入卡") {
    @Previewable @FocusState var focusedField: QuoteFeature.State.Field?

    QuoteInputsCard(
        domesticShippingTWD: .constant(60),
        foreignDomesticShipping: .constant(5_000),
        internationalShippingTWD: .constant(180),
        itemPrice: .constant(100_000),
        targetMarginPercent: .constant(25),
        currencyCode: "KRW",
        focus: $focusedField,
        onCurrencyPickerTapped: {
        }
    )
    .padding()
}
