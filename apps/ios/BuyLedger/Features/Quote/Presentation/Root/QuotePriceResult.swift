//
//  QuotePriceResult.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 算得出建議售價時的報價結果，金額都是新台幣
struct QuotePriceResult: Equatable, Sendable {

    // MARK: - Properties

    /// 建議售價，讀不懂時為 `nil`
    let suggestedTWD: Decimal?

    /// 以建議售價收款時的獲利；售價是 0 時為 `nil`
    let profit: Profit?

    /// 依顯示順序的成本明細，各項金額相加等於總成本
    let breakdownItems: [QuoteBreakdownItem]

    /// 總成本，讀不懂時為 `nil`
    let totalCostTWD: Decimal?
}

// MARK: - Init

extension QuotePriceResult {

    /// 由共用模組的報價結果建立，費用依明細順序輪流配色
    ///
    /// - Parameters:
    ///   - estimate: 共用模組算出的報價結果
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ estimate: SharedPresentation.quote.QuoteEstimate.Available,
        reader: SharedFieldReader
    ) {
        var items: [QuoteBreakdownItem] = []
        var feeCount = 0
        for line in estimate.costLines {
            items.append(QuoteBreakdownItem(line, feeIndex: feeCount, reader: reader))
            if case .fee = line.kind.sealedType() {
                feeCount += 1
            }
        }
        self.init(
            suggestedTWD: reader.decimal(estimate.suggestedTwd, field: "suggestedTwd"),
            profit: estimate.profit.map {
                Profit(
                    amountTWD: reader.decimal($0.amountTwd, field: "profit.amountTwd"),
                    marginPercent: reader.decimal($0.marginPercent, field: "profit.marginPercent")
                )
            },
            breakdownItems: items,
            totalCostTWD: reader.decimal(estimate.totalCostTwd, field: "totalCostTwd")
        )
    }
}

// MARK: - Nested Types

extension QuotePriceResult {

    /// 以建議售價收款時的獲利
    struct Profit: Equatable, Sendable {

        /// 預估獲利，讀不懂時為 `nil`
        let amountTWD: Decimal?

        /// 預估毛利率百分比，30 代表 30%；讀不懂時為 `nil`
        let marginPercent: Decimal?
    }
}

#if DEBUG

// MARK: - Computed Properties

extension QuotePriceResult {

    /// Preview 使用的固定結果，對應 `QuoteViewState.sample` 的輸入
    static var sample: QuotePriceResult {
        QuotePriceResult(
            suggestedTWD: 1_630,
            profit: Profit(
                amountTWD: Decimal(sign: .plus, exponent: -3, significand: 495_175),
                marginPercent: Decimal(sign: .plus, exponent: -2, significand: 3_038)
            ),
            breakdownItems: [
                QuoteBreakdownItem(
                    id: "itemCost",
                    title: .catalog("orders.detail.label.itemCost"),
                    value: 1_000,
                    share: 0.881,
                    tone: .accent
                ),
                QuoteBreakdownItem(
                    id: "domesticShipping",
                    title: .catalog("quote.calculator.label.domesticShipping"),
                    value: 60,
                    share: 0.053,
                    tone: .indigo
                ),
                QuoteBreakdownItem(
                    id: "fee:包材費",
                    title: .verbatim("包材費"),
                    value: 30,
                    share: 0.026,
                    tone: .orange
                ),
                QuoteBreakdownItem(
                    id: "fee:金流手續費",
                    title: .verbatim("金流手續費"),
                    value: Decimal(sign: .plus, exponent: -3, significand: 44_825),
                    share: 0.04,
                    tone: .pink
                ),
            ],
            totalCostTWD: Decimal(sign: .plus, exponent: -3, significand: 1_134_825)
        )
    }
}

#endif
