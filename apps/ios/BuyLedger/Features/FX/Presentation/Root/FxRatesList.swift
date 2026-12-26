//
//  FxRatesList.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import LeoKit
import SwiftUI

/// 匯率工具的即時匯率列表
struct FxRatesList: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時幣別與匯率改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 要顯示的各幣別匯率
    let rates: [FxRateRow]

    /// 由 `FxViewState` 依 App 語言產生的匯率來源副標
    let rateSourceSubtitle: LocalizedStringResource

    // MARK: - Body

    /// 即時匯率列表內容
    var body: some View {
        LKCard(flush: true) {
            LazyVStack(spacing: LKSpacing.spacing0) {
                header

                rows
            }
        }
    }
}

// MARK: - Private Views

private extension FxRatesList {

    /// 列表標題列，標示下方匯率皆以新台幣為基準
    var header: some View {
        HStack {
            Text("fx.rates.label.liveRatesTo")
                .font(LKFont.label)
                .foregroundStyle(LKColor.textPrimary)

            Spacer()
        }
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.top, LKSpacing.spacing16)
        .padding(.bottom, LKSpacing.spacing8)
    }

    /// 依幣別逐列顯示匯率，列與列之間以分隔線隔開
    var rows: some View {
        ForEach(Array(rates.enumerated()), id: \.element.id) { index, row in
            rateRow(row)

            if index < rates.count - 1 {
                Divider()
                    .padding(.leading, LKSpacing.spacing16)
            }
        }
    }

    /// 顯示單一幣別的匯率列，輔助字級時匯率移到幣別下方
    ///
    /// - Parameter row: 要顯示的幣別與匯率
    /// - Returns: 匯率列 view
    @ViewBuilder
    func rateRow(_ row: FxRateRow) -> some View {
        let rateFormat: Decimal.FormatStyle = .number
            .precision(.fractionLength(4))
            .locale(locale)
        let optionalRateFormat = OptionalPlaceholderFormatStyle(rateFormat)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing12))

        layout {
            VStack(alignment: .leading) {
                Text(verbatim: "1 \(row.currencyCode)")
                    .font(LKFont.label)
                    .foregroundStyle(LKColor.textPrimary)

                Text(rateSourceSubtitle)
                    .font(LKFont.caption)
                    .foregroundStyle(LKColor.textSecondary)
            }

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer()
            }

            Text(row.rate, format: optionalRateFormat)
                .font(LKFont.title3.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(LKColor.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing12)
        .accessibilityElement(children: .combine)
        .accessibilityValue(optionalRateFormat.format(row.rate))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("有匯率資料") {
    let locale = AppLanguage.traditionalChinese.locale
    let viewState = FxViewState.sample

    FxRatesList(
        rates: viewState.listedRates,
        rateSourceSubtitle: viewState.rateSourceSubtitle(timeZone: .gmt, locale: locale)
    )
    .padding()
}

#Preview("尚無匯率資料") {
    let locale = AppLanguage.traditionalChinese.locale
    let viewState = FxViewState.sampleWithoutRates()

    FxRatesList(
        rates: viewState.listedRates,
        rateSourceSubtitle: viewState.rateSourceSubtitle(timeZone: .gmt, locale: locale)
    )
    .padding()
}

#endif
