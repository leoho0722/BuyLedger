//
//  OrderDetailSummaryView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import LeoKit
import SwiftUI

/// 訂單詳情的財務摘要卡片
struct OrderDetailSummaryView: View {

    // MARK: - Properties

    /// 系統選用的動態字級，用於無障礙字級下改採直排
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 目前選用的語系
    @Environment(\.locale) private var locale

    /// 獲利與收款摘要
    let financials: OrderDetailFinancials

    // MARK: - Body

    /// 呈現獲利與毛利率、收款、成本與費用合計的財務摘要卡片
    var body: some View {
        profitCard
    }
}

// MARK: - Private Views

private extension OrderDetailSummaryView {

    /// 收款、成本與獲利摘要卡片
    var profitCard: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing16) {
                profitSummary

                Divider()

                financialMetrics
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 獲利與毛利率，無障礙字級下改為直排
    @ViewBuilder
    var profitSummary: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                profitValues
            }
        } else {
            HStack(alignment: .bottom) {
                profitValues
            }
        }
    }

    /// 獲利與毛利率共用的文字內容
    @ViewBuilder
    var profitValues: some View {
        let profitValue = OptionalPlaceholderFormatStyle(
            .twd(locale: locale).sign(strategy: .always(showZero: true))
        )
        .format(financials.profit)

        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            Text("orders.detail.label.profit")
                .font(LKFont.footnote.weight(.semibold))
                .foregroundStyle(LKColor.textSecondary)

            Text(profitValue)
                .font(LKFont.display.weight(.bold))
                .foregroundStyle(profitColor)
                .monospacedDigit()
                .blSingleLineAmount()
        }
        // 合併朗讀，主要數值由 `accessibilityValue` 承載供 UI 測試讀取
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(BLAccessibilityID.Orders.detailSummaryTile(.profit))
        .accessibilityValue(profitValue)

        if !dynamicTypeSize.isAccessibilitySize {
            Spacer()
        }

        VStack(
            alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing,
            spacing: LKSpacing.spacing4
        ) {
            Text("orders.detail.label.grossMargin")
                .font(LKFont.footnote.weight(.semibold))
                .foregroundStyle(LKColor.textSecondary)

            Text(
                financials.margin.formatted(
                    .optionalPlaceholder(
                        Decimal.FormatStyle.Percent(locale: locale).precision(.fractionLength(1))
                    )
                )
            )
            .font(LKFont.title3.weight(.bold))
            .foregroundStyle(LKColor.textPrimary)
            .monospacedDigit()
            .blSingleLineAmount()
        }
        .accessibilityElement(children: .combine)
    }

    /// 收款、成本與費用合計，無障礙字級下改為直排
    @ViewBuilder
    var financialMetrics: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                metricValues
            }
        } else {
            HStack {
                metricValues
            }
        }
    }

    /// 收款、成本與費用合計共用的文字內容
    @ViewBuilder
    var metricValues: some View {
        let revenueValue = twdText(financials.revenue)
        let costValue = twdText(financials.totalCost)

        metric("orders.detail.label.totalPayment", value: revenueValue)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(BLAccessibilityID.Orders.detailSummaryTile(.revenue))
            .accessibilityValue(revenueValue)

        if !dynamicTypeSize.isAccessibilitySize {
            Spacer()
        }

        metric("orders.detail.label.totalCost", value: costValue)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(BLAccessibilityID.Orders.detailSummaryTile(.cost))
            .accessibilityValue(costValue)

        if !dynamicTypeSize.isAccessibilitySize {
            Spacer()
        }

        metric("orders.detail.label.fees", value: twdText(financials.fees))
            .accessibilityElement(children: .combine)
    }

    /// 顯示單一財務指標
    ///
    /// - Parameters:
    ///   - title: 指標標題
    ///   - value: 指標值
    /// - Returns: 指標 view
    @ViewBuilder
    func metric(_ title: LocalizedStringResource, value: String) -> some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            Text(title)
                .font(LKFont.caption)
                .foregroundStyle(LKColor.textSecondary)

            Text(value)
                .font(LKFont.subhead.weight(.semibold))
                .foregroundStyle(LKColor.textPrimary)
                .monospacedDigit()
                .blSingleLineAmount()
        }
    }
}

// MARK: - Private Method

private extension OrderDetailSummaryView {

    /// 獲利文字的顏色，零或正數為綠色、負數為紅色，沒有金額時為次要文字色
    var profitColor: Color {
        guard financials.profit != nil else {
            return LKColor.textSecondary
        }
        return financials.isProfitNegative ? LKColor.dangerInk : LKColor.successInk
    }

    /// 新台幣金額文字；數值讀不懂時顯示「—」
    ///
    /// - Parameter amount: 金額
    /// - Returns: 依 App 語系格式化的文字
    func twdText(_ amount: Decimal?) -> String {
        amount.formatted(.optionalPlaceholder(.twd(locale: locale)))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("訂單詳情區段") {
    OrderDetailSummaryView(financials: OrderDetailContent.sample.financials)
}

#endif
