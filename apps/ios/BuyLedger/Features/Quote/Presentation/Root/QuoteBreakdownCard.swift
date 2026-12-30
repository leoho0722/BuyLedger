//
//  QuoteBreakdownCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import LeoKit
import SwiftUI

/// 報價試算的成本拆解卡片
struct QuoteBreakdownCard: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時名稱與金額改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 報價的結果，決定顯示成本明細或說明
    let estimate: QuoteViewState.Estimate

    /// 可用比例用盡、沒有建議售價時顯示的說明
    let shareUnavailableMessage: LocalizedStringResource

    // MARK: - Body

    /// 成本拆解卡片內容：沒有匯率或沒有建議售價時改顯示說明，不列任何金額
    @ViewBuilder
    var body: some View {
        switch estimate {
        case .rateUnavailable:
            unavailableContent

        case .shareUnavailable:
            noEstimateContent(message: shareUnavailableMessage)

        case .outOfRange:
            noEstimateContent(message: "quote.calculator.message.amountOutOfRange")

        case .available(let result):
            usableContent(result: result)
        }
    }
}

// MARK: - Private Views

private extension QuoteBreakdownCard {

    /// 無匯率時顯示的說明性空狀態
    var unavailableContent: some View {
        LKCard {
            LKEmptyState(
                AppLanguage.resolve(
                    "quote.calculator.label.exchangeRateUnavailable",
                    locale: locale
                ),
                systemImage: "dollarsign.arrow.circlepath",
                message: AppLanguage.resolve(
                    "quote.calculator.message.networkConnectionNeeded",
                    locale: locale
                )
            )
            .frame(maxWidth: .infinity)
        }
    }

    /// 組出有匯率但沒有建議售價時的說明性空狀態：收款基準費用的金額算不出來，不顯示任何數字
    ///
    /// - Parameter message: 沒有建議售價的原因
    /// - Returns: 不列任何金額的說明
    func noEstimateContent(message: LocalizedStringResource) -> some View {
        LKCard {
            LKEmptyState(
                AppLanguage.resolve(
                    "quote.calculator.label.breakdownUnavailable",
                    locale: locale
                ),
                systemImage: "percent",
                message: AppLanguage.resolve(message, locale: locale)
            )
            .frame(maxWidth: .infinity)
        }
    }

    /// 組出有建議售價時的成本拆解內容
    ///
    /// - Parameter result: 建議售價與逐項成本明細
    /// - Returns: 逐項成本列與總成本
    func usableContent(result: QuotePriceResult) -> some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                Text("orders.detail.label.costBreakdown")
                    .font(LKFont.labelSm)
                    .foregroundStyle(LKColor.textSecondary)
                    .textCase(.uppercase)

                ForEach(result.breakdownItems) {
                    breakdownRow(item: $0)
                }

                Divider()

                totalRow(costTWD: result.totalCostTWD)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 組出成本拆解的一列，顯示比例長條與 TWD 金額，無障礙字級時名稱與金額上下排列
    ///
    /// - Parameter item: 成本拆解項目
    /// - Returns: 成本拆解列 view
    @ViewBuilder
    func breakdownRow(item: QuoteBreakdownItem) -> some View {
        let amount = OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(item.value)

        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            layout {
                titleText(item.title)
                    .font(LKFont.labelSm)
                    .foregroundStyle(LKColor.textPrimary)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer()
                }

                // 費用名稱太長時由名稱換行，金額維持原本的大小
                Text(amount)
                    .blSingleLineAmount()
                    .font(LKFont.caption)
                    .foregroundStyle(LKColor.textSecondary)
                    .monospacedDigit()
                    .layoutPriority(1)
            }

            ProgressView(value: min(max(item.share, 0), 1))
                .progressViewStyle(
                    BLProgressViewStyle(tint: color(for: item.tone), track: LKColor.bgInset)
                )
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(BLAccessibilityID.Quote.breakdownRow(item.id))
    }

    /// 組出拆解項目的標題，費用名稱是使用者資料，原樣顯示
    ///
    /// - Parameter title: 拆解項目的標題
    /// - Returns: 標題文字
    func titleText(_ title: QuoteBreakdownItem.Title) -> Text {
        switch title {
        case .catalog(let resource):
            Text(resource)

        case .verbatim(let name):
            Text(verbatim: name)
        }
    }

    /// 組出總成本列，無障礙字級時名稱與金額上下排列
    ///
    /// - Parameter costTWD: 總成本 TWD，讀不懂時為 `nil`
    /// - Returns: 總成本列
    func totalRow(costTWD: Decimal?) -> some View {
        layout {
            Text("orders.detail.label.totalCost")
                .font(LKFont.label)
                .foregroundStyle(LKColor.textPrimary)

            Spacer()

            Text(costTWD, format: .optionalPlaceholder(.twd(locale: locale)))
                .blSingleLineAmount()
                .font(LKFont.label.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(LKColor.textPrimary)
                .layoutPriority(1)
        }
        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
    }
}

// MARK: - Private Method

private extension QuoteBreakdownCard {

    /// 一般字級時名稱與金額橫排，無障礙字級時上下排列
    var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing0))
            : AnyLayout(HStackLayout())
    }

    /// 取得拆解項目語意色調對應的色盤顏色；LeoKit 沒有分類用的顏色
    ///
    /// - Parameter tone: 拆解項目的語意色調
    /// - Returns: 該色調在色盤中的顏色
    func color(for tone: QuoteBreakdownItem.Tone) -> Color {
        switch tone {
        case .accent:
            .blAccent

        case .indigo:
            .blIndigo

        case .purple:
            .blPurple

        case .teal:
            .blTeal

        case .orange:
            .blOrange

        case .pink:
            .blPink

        case .yellow:
            .blYellow
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("可試算含費用") {
    let viewState = QuoteViewState.sample

    QuoteBreakdownCard(
        estimate: viewState.estimate,
        shareUnavailableMessage: viewState.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#Preview("可用比例用盡") {
    QuoteBreakdownCard(
        estimate: .shareUnavailable,
        shareUnavailableMessage: QuoteViewState.sample.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#Preview("金額超出範圍") {
    QuoteBreakdownCard(
        estimate: .outOfRange,
        shareUnavailableMessage: QuoteViewState.sample.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#Preview("無可用匯率") {
    QuoteBreakdownCard(
        estimate: .rateUnavailable,
        shareUnavailableMessage: QuoteViewState.sample.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#endif
