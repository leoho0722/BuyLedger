//
//  QuotePricingParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

@testable import BuyLedger

/// 報價試算的外幣換算、建議售價與預估獲利
///
/// - Note: 外幣除以匯率可能除不盡，換算出的金額捨入到小數 4 位再比對；建議售價與毛利率照公式的結果比對
struct QuotePricingParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "quote-pricing"
}

// MARK: - Nested Types

extension QuotePricingParity {

    /// 案例輸入
    struct Input: Codable {

        /// 國內運費，新台幣
        var domesticShippingTWD: CanonicalDecimal = 0

        /// 費用清單
        var feeEntries: [ParityFeeEntry] = []

        /// 來源國當地運費，來源幣別
        var foreignDomesticShipping: CanonicalDecimal = 0

        /// 來源幣別
        var fromCurrency = "TWD"

        /// 國際運費，新台幣
        var internationalShippingTWD: CanonicalDecimal = 0

        /// 商品本金，來源幣別
        var itemPrice: CanonicalDecimal = 0

        /// 匯率快照；尚未取得時為缺值
        @ExplicitNull var rateSnapshot: RateSnapshot? = nil

        /// 目標毛利百分比
        var targetMarginPercent: CanonicalDecimal = 0
    }

    /// 匯率快照
    struct RateSnapshot: Codable {

        /// 基準幣別
        var base: String

        /// 1 單位基準幣別可換多少各幣別
        var rates: [String: CanonicalDecimal]
    }

    /// 案例結果
    struct Expected: Codable {

        /// 可用比例
        var availableShare: CanonicalDecimal

        /// 成本拆解，依畫面的排列順序；沒有建議售價時為缺值
        @ExplicitNull var breakdownItems: [BreakdownItem]?

        /// 畫面顯示的建議售價；匯率不可用或算不出來時為缺值
        @ExplicitNull var displayedSuggestedTWD: CanonicalDecimal?

        /// 成本拆解卡的總成本
        var displayedTotalCostTWD: CanonicalDecimal

        /// 預估毛利率百分比
        @ExplicitNull var estimatedMarginPercent: CanonicalDecimal?

        /// 預估獲利
        @ExplicitNull var estimatedProfitTWD: CanonicalDecimal?

        /// 來源國當地運費折合新台幣
        var foreignDomesticTWD: CanonicalDecimal

        /// 建議售價下方的訊息種類
        var heroMessage: String

        /// 商品本金折合新台幣
        var itemTWD: CanonicalDecimal

        /// 小計
        var subtotalTWD: CanonicalDecimal

        /// 建議售價；沒有可用比例時為缺值
        @ExplicitNull var suggestedTWD: CanonicalDecimal?
    }

    /// 成本拆解的一列
    struct BreakdownItem: Codable {

        /// 金額
        var amount: CanonicalDecimal

        /// 區塊的識別字串
        var id: String
    }
}

// MARK: - ParitySubjectProtocol

extension QuotePricingParity: ParitySubjectProtocol {

    /// 換算、缺少匯率與新台幣報價的案例
    var cases: [ParityCase<Input>] {
        conversionCases + missingRateCases + twdCases
    }

    /// 試算報價
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 報價結果
    func evaluate(_ input: Input) -> Expected {
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(
                fromCurrency: CurrencyCode(rawValue: input.fromCurrency),
                snapshot: input.rateSnapshot.map(makeSnapshot)
            ),
            itemPrice: input.itemPrice.value,
            foreignDomesticShipping: input.foreignDomesticShipping.value,
            domesticShippingTWD: input.domesticShippingTWD.value,
            internationalShippingTWD: input.internationalShippingTWD.value,
            targetMarginPercent: input.targetMarginPercent.value,
            feeEntries: input.feeEntries.map(\.orderFeeEntry)
        )
        return Expected(
            availableShare: CanonicalDecimal(state.availableShare),
            breakdownItems: state.breakdownItems.map { items in
                items.map { BreakdownItem(amount: converted($0.value), id: $0.id) }
            },
            displayedSuggestedTWD: state.displayedSuggestedTWD.map(CanonicalDecimal.init),
            displayedTotalCostTWD: converted(state.displayedTotalCostTWD),
            estimatedMarginPercent: state.estimatedMarginPercent.map(CanonicalDecimal.init),
            estimatedProfitTWD: state.estimatedProfitTWD.map(converted),
            foreignDomesticTWD: converted(state.foreignDomesticTWD),
            heroMessage: identifier(of: state.heroMessage),
            itemTWD: converted(state.itemTWD),
            subtotalTWD: converted(state.subtotalTWD),
            suggestedTWD: state.suggestedTWD.map(CanonicalDecimal.init)
        )
    }
}

// MARK: - Private Method

private extension QuotePricingParity {

    /// 以匯率換算的案例
    var conversionCases: [ParityCase<Input>] {
        [
            ParityCase(
                name: "JPY divided by a rate that does not terminate",
                input: Input(
                    fromCurrency: "JPY",
                    itemPrice: 1_200,
                    rateSnapshot: twdBased(["JPY": "4.75"]),
                    targetMarginPercent: 30
                )
            ),
            ParityCase(
                name: "KRW with every shipping cost and fee base",
                input: Input(
                    domesticShippingTWD: 60,
                    feeEntries: [
                        ParityFeeEntry(name: "Platform fee", value: "0.05"),
                        ParityFeeEntry(
                            name: "Card fee",
                            rateBase: .foreignCardPayment,
                            rounding: .roundHalfUp,
                            value: "0.015"
                        ),
                        ParityFeeEntry(name: "Packing", calculation: .fixedAmount, value: "30.5"),
                    ],
                    foreignDomesticShipping: 3_000,
                    fromCurrency: "KRW",
                    internationalShippingTWD: 150,
                    itemPrice: 30_000,
                    rateSnapshot: twdBased(["KRW": "43.86", "JPY": "4.75"]),
                    targetMarginPercent: "12.5"
                )
            ),
            ParityCase(
                name: "converted price that lands on a ten dollar step",
                input: Input(
                    fromCurrency: "JPY",
                    itemPrice: 300,
                    rateSnapshot: twdBased(["JPY": "1.5"]),
                    targetMarginPercent: 50
                )
            ),
            wholeConversion("fee rounded down on a whole converted amount", rounding: .roundDown),
            wholeConversion("fee rounded up on a whole converted amount", rounding: .roundUp),
            wholeConversion(
                "fee rounded down on price and shipping whole only together",
                rounding: .roundDown,
                shipping: 1
            ),
            ParityCase(
                name: "whole fee rounded down on a conversion that does not terminate",
                input: Input(
                    feeEntries: [
                        ParityFeeEntry(
                            name: "Card fee",
                            rateBase: .foreignCardPayment,
                            rounding: .roundDown,
                            value: "0.015"
                        ),
                    ],
                    fromCurrency: "JPY",
                    itemPrice: 15_708,
                    rateSnapshot: twdBased(["JPY": "4.7124"])
                )
            ),
            ParityCase(
                name: "snapshot based on the source currency",
                input: Input(
                    fromCurrency: "USD",
                    itemPrice: "19.99",
                    rateSnapshot: RateSnapshot(base: "USD", rates: ["TWD": "32.45"]),
                    targetMarginPercent: 20
                )
            ),
        ]
    }

    /// 沒有可用匯率的案例
    var missingRateCases: [ParityCase<Input>] {
        [
            ParityCase(
                name: "no rate snapshot",
                input: Input(fromCurrency: "JPY", itemPrice: 1_200, targetMarginPercent: 30)
            ),
            ParityCase(
                name: "currency missing from the snapshot",
                input: Input(
                    fromCurrency: "JPY",
                    itemPrice: 1_200,
                    rateSnapshot: twdBased(["KRW": "43.86"])
                )
            ),
            ParityCase(
                name: "rate of zero",
                input: Input(
                    domesticShippingTWD: 60,
                    fromCurrency: "JPY",
                    itemPrice: 1_200,
                    rateSnapshot: twdBased(["JPY": 0])
                )
            ),
        ]
    }

    /// 以新台幣報價，不需要匯率的案例
    var twdCases: [ParityCase<Input>] {
        let chargedFees = [
            ParityFeeEntry(name: "Fee 10", value: "0.05"),
            ParityFeeEntry(name: "Fee 2", value: "0.02"),
        ]
        return [
            ParityCase(name: "nothing entered", input: Input()),
            ParityCase(
                name: "suggested price rounds up to ten dollars",
                input: Input(itemPrice: 1_000, targetMarginPercent: 30)
            ),
            ParityCase(
                name: "suggested price that needs no rounding",
                input: Input(itemPrice: 1_000, targetMarginPercent: 50)
            ),
            ParityCase(
                name: "charged amount fees reduce the available share",
                input: Input(
                    domesticShippingTWD: 100,
                    feeEntries: chargedFees,
                    internationalShippingTWD: 75,
                    itemPrice: 1_000,
                    targetMarginPercent: 30
                )
            ),
            ParityCase(
                name: "target margin that leaves no share",
                input: Input(feeEntries: chargedFees, itemPrice: 1_000, targetMarginPercent: 93)
            ),
        ]
    }

    /// 商品與當地運費合計 475 日圓，換算後剛好是整數新台幣，再以它計算有取整方式的費用
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - rounding: 費用的取整方式
    ///   - shipping: 合計之中的當地運費，日圓；不是 0 時兩筆金額各自換算都除不盡
    /// - Returns: 案例
    func wholeConversion(
        _ name: String,
        rounding: FeeRounding,
        shipping: Decimal = 0
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                feeEntries: [
                    ParityFeeEntry(
                        name: "Card fee",
                        rateBase: .foreignCardPayment,
                        rounding: rounding,
                        value: "0.01"
                    ),
                ],
                foreignDomesticShipping: CanonicalDecimal(shipping),
                fromCurrency: "JPY",
                itemPrice: CanonicalDecimal(475 - shipping),
                rateSnapshot: twdBased(["JPY": "4.75"])
            )
        )
    }

    /// 建立以新台幣為基準的匯率快照
    ///
    /// - Parameter rates: 1 元新台幣可換多少各幣別
    /// - Returns: 匯率快照
    func twdBased(_ rates: [String: CanonicalDecimal]) -> RateSnapshot {
        RateSnapshot(base: "TWD", rates: rates)
    }

    /// 還原成報價使用的匯率快照，時間不影響換算
    ///
    /// - Parameter snapshot: 案例的匯率快照
    /// - Returns: 報價使用的匯率快照
    func makeSnapshot(_ snapshot: RateSnapshot) -> FxRateSnapshot {
        FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: CurrencyCode(rawValue: snapshot.base),
            rates: Dictionary(
                uniqueKeysWithValues: snapshot.rates.map { code, rate in
                    (CurrencyCode(rawValue: code), rate.value)
                }
            )
        )
    }

    /// 把換算出的金額捨入到小數 4 位，剛好一半時遠離零
    ///
    /// - Parameter amount: 由外幣換算出的金額
    /// - Returns: 寫進對照檔的金額
    func converted(_ amount: Decimal) -> CanonicalDecimal {
        var source = amount
        var rounded = Decimal()
        NSDecimalRound(
            &rounded,
            &source,
            4,
            .plain
        )
        return CanonicalDecimal(rounded)
    }

    /// 取得訊息種類的名稱
    ///
    /// - Parameter message: 建議售價下方的訊息
    /// - Returns: 訊息種類的名稱
    func identifier(of message: QuoteFeature.HeroMessage) -> String {
        switch message {
        case .estimate:
            "estimate"

        case .marginTooHigh:
            "marginTooHigh"

        case .noEstimate:
            "noEstimate"

        case .rateUnavailable:
            "rateUnavailable"
        }
    }
}
