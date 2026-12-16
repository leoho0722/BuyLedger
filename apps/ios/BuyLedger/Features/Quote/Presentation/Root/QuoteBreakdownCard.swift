//
//  QuoteBreakdownCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import SwiftUI

/// 報價試算的成本拆解卡片
struct QuoteBreakdownCard: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時總成本列改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 依成本項目金額計算其占總成本的比例
    let costShare: (Decimal) -> Double

    /// 總成本 TWD
    let costTWD: Decimal

    /// 是否有可用匯率資料
    let hasUsableRate: Bool

    /// 逐項成本明細，各項金額相加等於 `costTWD`；沒有建議售價時為 `nil`
    let items: [QuoteFeature.State.BreakdownItem]?

    /// 沒有建議售價時顯示的說明
    let shareUnavailableMessage: LocalizedStringResource

    // MARK: - Body

    /// 成本拆解卡片內容：沒有匯率或沒有建議售價時改顯示說明，不列任何金額
    @ViewBuilder
    var body: some View {
        if !hasUsableRate {
            unavailableContent
        } else if let items {
            usableContent(items: items)
        } else {
            shareUnavailableContent
        }
    }
}

// MARK: - Private Views

private extension QuoteBreakdownCard {

    /// 無匯率時顯示的說明性空狀態
    var unavailableContent: some View {
        BLCard {
            ContentUnavailableView {
                Label(
                    "quote.calculator.label.exchangeRateAvailable",
                    systemImage: "dollarsign.arrow.circlepath"
                )
            } description: {
                Text("quote.calculator.message.networkConnectionNeeded")
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// 可用比例用盡、沒有建議售價時顯示的說明性空狀態：收款基準費用的金額算不出來，不顯示任何數字
    var shareUnavailableContent: some View {
        BLCard {
            ContentUnavailableView {
                Label("quote.calculator.label.breakdownUnavailable", systemImage: "percent")
            } description: {
                Text(shareUnavailableMessage)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// 組出有建議售價時的成本拆解內容
    ///
    /// - Parameter items: 逐項成本明細
    /// - Returns: 逐項成本列與總成本
    func usableContent(items: [QuoteFeature.State.BreakdownItem]) -> some View {
        BLCard {
            VStack(alignment: .leading, spacing: BLSpacing.medium) {
                Text("orders.detail.label.costBreakdown")
                    .font(BLTypographyStyle.caption.font.weight(.semibold))
                    .foregroundStyle(.blSecondaryLabel)
                    .textCase(.uppercase)

                ForEach(items) {
                    breakdownRow(item: $0)
                }

                Divider()

                totalRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 組出成本拆解的一列，顯示比例與 TWD 金額；費用名稱是使用者資料，原樣顯示
    ///
    /// - Parameter item: 成本拆解項目
    /// - Returns: 成本拆解列 view
    @ViewBuilder
    func breakdownRow(item: QuoteFeature.State.BreakdownItem) -> some View {
        switch item.title {
        case .catalog(let resource):
            BLProgressView(
                tint: color(for: item.tone),
                title: resource,
                trailingText: item.value.formatted(.twd(locale: locale)),
                value: costShare(item.value)
            )
            .accessibilityIdentifier(BLAccessibilityID.Quote.breakdownRow(item.id))

        case .verbatim(let name):
            BLProgressView(
                tint: color(for: item.tone),
                verbatimTitle: name,
                trailingText: item.value.formatted(.twd(locale: locale)),
                value: costShare(item.value)
            )
            .accessibilityIdentifier(BLAccessibilityID.Quote.breakdownRow(item.id))
        }
    }

    /// 總成本列，無障礙字級時名稱與金額上下排列
    var totalRow: some View {
        layout {
            Text("orders.detail.label.totalCost")
                .font(BLTypographyStyle.subhead.font.weight(.semibold))
                .foregroundStyle(.blLabel)

            Spacer()

            Text(costTWD, format: .twd(locale: locale))
                .font(BLTypographyStyle.subhead.font.bold())
                .monospacedDigit()
                .foregroundStyle(.blLabel)
        }
        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
    }
}

// MARK: - Private Method

private extension QuoteBreakdownCard {

    /// 一般字級時名稱與金額橫排，無障礙字級時上下排列
    var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout())
    }

    /// 取得拆解項目語意色調對應的色盤顏色
    ///
    /// - Parameter tone: 拆解項目的語意色調
    /// - Returns: 該色調在色盤中的顏色
    func color(for tone: QuoteFeature.State.BreakdownItem.Tone) -> Color {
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

#Preview("可試算含費用") {
    let state = QuoteFeature.State(
        rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: FxRateSnapshot.fallback),
        itemPrice: 100_000,
        foreignDomesticShipping: 5_000,
        domesticShippingTWD: 60,
        internationalShippingTWD: 180,
        targetMarginPercent: 25,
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
        ]
    )

    return QuoteBreakdownCard(
        costShare: {
            state.costShare(of: $0)
        },
        costTWD: state.displayedTotalCostTWD,
        hasUsableRate: state.rateSource.hasUsableRate,
        items: state.breakdownItems,
        shareUnavailableMessage: state.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#Preview("可用比例用盡") {
    let state = QuoteFeature.State(
        rateSource: QuoteRateFeature.State(fromCurrency: .twd),
        itemPrice: 1_000,
        targetMarginPercent: 100,
        feeEntries: []
    )

    return QuoteBreakdownCard(
        costShare: {
            state.costShare(of: $0)
        },
        costTWD: state.displayedTotalCostTWD,
        hasUsableRate: state.rateSource.hasUsableRate,
        items: state.breakdownItems,
        shareUnavailableMessage: state.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}

#Preview("無可用匯率") {
    let state = QuoteFeature.State(
        rateSource: QuoteRateFeature.State(fromCurrency: .krw),
        internationalShippingTWD: 180,
        feeEntries: []
    )

    return QuoteBreakdownCard(
        costShare: {
            state.costShare(of: $0)
        },
        costTWD: state.displayedTotalCostTWD,
        hasUsableRate: state.rateSource.hasUsableRate,
        items: state.breakdownItems,
        shareUnavailableMessage: state.targetMarginLimitMessage(
            locale: AppLanguage.traditionalChinese.locale
        )
    )
    .padding()
}
