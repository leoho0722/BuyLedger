//
//  QuoteFeaturePricingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/15.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `QuoteFeature.State` 報價公式的單元測試，涵蓋小計、可用比例、建議售價與以建議售價當收款的預估毛利
struct QuoteFeaturePricingTests {

    // spectra-scenario: quote-pricing-formula / Entered target matches the reported margin
    // spectra-scenario: quote-pricing-formula / Entered target matches the reported margin / suggested price by target margin
    /// 驗證建議售價為小計除以可用比例並無條件進位到十元，預估毛利以建議售價當收款算出，與範例表顯示的毛利一致
    ///
    /// - Parameter example: 範例表的一列，含報價輸入、預期的建議售價與預期顯示的毛利
    /// - Note: 毛利的比對方式是把預估毛利率轉成比例，以最多一位小數的百分比樣式格式化後比對文字
    @Test(arguments: [
        SuggestedPriceExample(
            itemPrice: 1_000,
            domesticShippingTWD: 0,
            internationalShippingTWD: 0,
            feeEntries: [],
            targetMarginPercent: 0,
            expectedSuggestedTWD: 1_000,
            expectedMarginText: "0%"
        ),
        SuggestedPriceExample(
            itemPrice: 1_000,
            domesticShippingTWD: 0,
            internationalShippingTWD: 0,
            feeEntries: [],
            targetMarginPercent: 30,
            expectedSuggestedTWD: 1_430,
            expectedMarginText: "30.1%"
        ),
        SuggestedPriceExample(
            itemPrice: 1_000,
            domesticShippingTWD: 0,
            internationalShippingTWD: 0,
            feeEntries: [],
            targetMarginPercent: 50,
            expectedSuggestedTWD: 2_000,
            expectedMarginText: "50%"
        ),
        SuggestedPriceExample(
            itemPrice: 1_000,
            domesticShippingTWD: 100,
            internationalShippingTWD: 75,
            feeEntries: Self.makeChargedAmountRateEntries(),
            targetMarginPercent: 30,
            expectedSuggestedTWD: 1_870,
            expectedMarginText: "30.1%"
        ),
    ])
    func suggestedTWD_毛利範例表_售價與預估毛利符合範例(example: SuggestedPriceExample) {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: example.itemPrice,
            domesticShippingTWD: example.domesticShippingTWD,
            internationalShippingTWD: example.internationalShippingTWD,
            targetMarginPercent: example.targetMarginPercent,
            feeEntries: example.feeEntries
        )

        // When
        let suggestedTWD = state.suggestedTWD
        let marginText = percentText(of: state.estimatedMarginPercent)

        // Then
        #expect(suggestedTWD == example.expectedSuggestedTWD)
        #expect(marginText == example.expectedMarginText)
    }

    // spectra-scenario: quote-pricing-formula / Fixed and foreign-card-based entries enter the subtotal
    /// 驗證固定金額與以國外刷卡支付金額計算的費用併入小計，以收款計算的比例費用只從可用比例扣除，不併入小計
    @Test
    func suggestedTWD_固定金額與國外刷卡基準費用_併入小計() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            foreignDomesticShipping: 0,
            domesticShippingTWD: 60,
            internationalShippingTWD: 100,
            targetMarginPercent: 30,
            feeEntries: [
                Self.makeEntry(name: "刷卡手續費", rateBase: .foreignCardPayment, value: "0.015"),
                Self.makeEntry(name: "包材費", calculation: .fixedAmount, value: "30"),
                Self.makeEntry(name: "平台手續費", value: "0.05"),
                Self.makeEntry(name: "金流手續費", value: "0.02"),
                Self.makeEntry(name: "超商代收", value: "0.01"),
            ]
        )

        // When
        let subtotalTWD = state.subtotalTWD
        let availableShare = state.availableShare
        let suggestedTWD = state.suggestedTWD

        // Then
        #expect(subtotalTWD == 1_205)
        #expect(availableShare == Decimal.literal("0.62"))
        #expect(suggestedTWD == 1_950)
    }

    // spectra-scenario: quote-pricing-formula / Reaching the bound produces an explanation, not a number
    /// 驗證收款基準比例費用合計 7% 時，目標毛利達 93% 以上會用盡可用比例，不提供建議售價、預估獲利與預估毛利，hero 改顯示說明
    ///
    /// - Parameter targetMarginPercent: 目標毛利百分比，93 剛好用盡可用比例，100 超過
    @Test(arguments: [Decimal(93), Decimal(100)])
    func suggestedTWD_目標毛利用盡可用比例_不提供售價與預估(targetMarginPercent: Decimal) {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            targetMarginPercent: targetMarginPercent,
            feeEntries: Self.makeChargedAmountRateEntries()
        )

        // When
        let suggestedTWD = state.suggestedTWD
        let displayedSuggestedTWD = state.displayedSuggestedTWD
        let estimatedProfitTWD = state.estimatedProfitTWD
        let estimatedMarginPercent = state.estimatedMarginPercent
        let heroMessage = state.heroMessage

        // Then
        #expect(state.hasAvailableShare == false)
        #expect(suggestedTWD == nil)
        #expect(displayedSuggestedTWD == nil)
        #expect(estimatedProfitTWD == nil)
        #expect(estimatedMarginPercent == nil)
        #expect(heroMessage == .marginTooHigh)
    }

    // spectra-scenario: quote-pricing-formula / Just below the bound still computes
    /// 驗證收款基準比例費用合計 7% 時，目標毛利 92% 只剩 1% 可用比例，仍算出建議售價 10 萬元與預估毛利
    @Test
    func suggestedTWD_目標毛利略低於用盡可用比例_仍算出建議售價() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            targetMarginPercent: 92,
            feeEntries: Self.makeChargedAmountRateEntries()
        )

        // When
        let suggestedTWD = state.suggestedTWD
        let marginText = percentText(of: state.estimatedMarginPercent)

        // Then
        #expect(state.hasAvailableShare)
        #expect(suggestedTWD == 100_000)
        #expect(marginText == "92%")
    }

    // spectra-scenario: quote-pricing-formula / Lowering the target restores the figures
    /// 驗證目標毛利從用盡可用比例降到略低於上限後，建議售價、預估獲利與預估毛利恢復顯示
    @Test
    @MainActor
    func binding_目標毛利由上限降到上限以下_恢復建議售價與預估() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                rateSource: QuoteRateFeature.State(fromCurrency: .twd),
                itemPrice: 1_000,
                targetMarginPercent: 93,
                feeEntries: Self.makeChargedAmountRateEntries()
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(\.binding.targetMarginPercent, 92) {
            $0.targetMarginPercent = 92
        }

        // Then
        #expect(store.state.suggestedTWD == 100_000)
        #expect(store.state.estimatedProfitTWD == 92_000)
        #expect(percentText(of: store.state.estimatedMarginPercent) == "92%")
    }

    /// 驗證以建議售價當收款建立的訂單摘要，毛利等於報價顯示的預估毛利，獲利也相同
    @Test
    func estimatedMarginPercent_以建議售價當收款_等於訂單摘要的毛利() {
        // Given
        let feeEntries = Self.makeChargedAmountRateEntries()
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            domesticShippingTWD: 100,
            internationalShippingTWD: 75,
            targetMarginPercent: 30,
            feeEntries: feeEntries
        )
        let summary = OrderSummary(
            itemCost: 1_000,
            domesticShipping: 100,
            internationalShipping: 75,
            foreignDomesticShipping: 0,
            chargedAmount: 1_870,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: feeEntries
        )

        // When
        let suggestedTWD = state.suggestedTWD
        let estimatedProfitTWD = state.estimatedProfitTWD
        let estimatedMarginPercent = state.estimatedMarginPercent

        // Then
        #expect(suggestedTWD == 1_870)
        #expect(estimatedProfitTWD == Decimal.literal("563.6"))
        #expect(estimatedProfitTWD == summary.profit)
        #expect(estimatedMarginPercent == summary.margin * 100)
        #expect(estimatedMarginPercent == Decimal.literal("30.13903743"))
    }

    // spectra-scenario: quote-pricing-formula / A foreign amount that converts to a whole number
    // spectra-scenario: quote-pricing-formula / Item price and shipping that add up to a whole number
    /// 驗證國外刷卡支付金額換算後剛好是 100 元時，捨去尾數的 1% 刷卡費是 1 元，商品與當地運費各自除不盡時也一樣
    ///
    /// - Parameters:
    ///   - itemPrice: 商品本金，日圓
    ///   - foreignDomesticShipping: 來源國當地運費，日圓
    @Test(arguments: [(Decimal(475), Decimal(0)), (Decimal(474), Decimal(1))])
    func estimatedSummary_國外刷卡金額換算後為整數_捨去的費用不少一元(
        itemPrice: Decimal,
        foreignDomesticShipping: Decimal
    ) {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(
                fromCurrency: .jpy,
                snapshot: FxRateSnapshot(
                    date: Date(timeIntervalSince1970: 0),
                    base: .twd,
                    rates: [.jpy: Decimal.literal("4.75")]
                )
            ),
            itemPrice: itemPrice,
            foreignDomesticShipping: foreignDomesticShipping,
            feeEntries: [
                Self.makeEntry(
                    name: "刷卡手續費",
                    rateBase: .foreignCardPayment,
                    rounding: .roundDown,
                    value: "0.01"
                ),
            ]
        )

        // When
        let subtotalTWD = state.subtotalTWD
        let fees = state.estimatedSummary?.fees

        // Then
        #expect(subtotalTWD == 101)
        #expect(fees == 1)
    }

    // spectra-scenario: quote-pricing-formula / A conversion that does not terminate with a whole fee
    /// 驗證 15,708 日圓以 4.7124 換算除不盡時，捨去尾數的 1.5% 刷卡費是 50 元，不是 49 元
    @Test
    func estimatedSummary_換算除不盡而費用剛好是整數_捨去的費用不少一元() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(
                fromCurrency: .jpy,
                snapshot: FxRateSnapshot(
                    date: Date(timeIntervalSince1970: 0),
                    base: .twd,
                    rates: [.jpy: Decimal.literal("4.7124")]
                )
            ),
            itemPrice: 15_708,
            feeEntries: [
                Self.makeEntry(
                    name: "刷卡手續費",
                    rateBase: .foreignCardPayment,
                    rounding: .roundDown,
                    value: "0.015"
                ),
            ]
        )

        // When
        let fees = state.estimatedSummary?.fees

        // Then
        #expect(fees == 50)
    }

    /// 驗證商品金額 0.1 加來源國當地運費 0.2 的小計精確等於 0.3，不因二進位浮點產生誤差
    @Test
    func subtotalTWD_十進位金額相加_沒有二進位浮點誤差() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: Decimal.literal("0.1"),
            foreignDomesticShipping: Decimal.literal("0.2"),
            feeEntries: []
        )

        // When
        let subtotalTWD = state.subtotalTWD

        // Then
        #expect(subtotalTWD == Decimal.literal("0.3"))
    }
}

// MARK: - Nested Types

extension QuoteFeaturePricingTests {

    /// 建議售價範例表的一列，含報價輸入、預期的建議售價與預期顯示的毛利
    struct SuggestedPriceExample: Sendable {

        /// 商品本金 (TWD)
        let itemPrice: Decimal

        /// 國內運費 (TWD)
        let domesticShippingTWD: Decimal

        /// 國際運費 (TWD)
        let internationalShippingTWD: Decimal

        /// 報價套用的費用清單
        let feeEntries: [OrderFeeEntry]

        /// 目標毛利百分比
        let targetMarginPercent: Decimal

        /// 預期的建議售價 (TWD)
        let expectedSuggestedTWD: Decimal

        /// 預期顯示的預估毛利，最多一位小數的百分比文字
        let expectedMarginText: String
    }
}

// MARK: - Private Method

private extension QuoteFeaturePricingTests {

    /// 建立兩筆以收款計算的比例費用：平台手續費 5% (無條件進位) 與金流手續費 2%
    ///
    /// - Returns: 兩筆費用，比例合計為 7%
    static func makeChargedAmountRateEntries() -> [OrderFeeEntry] {
        [
            makeEntry(name: "平台手續費", rounding: .roundUp, value: "0.05"),
            makeEntry(name: "金流手續費", value: "0.02"),
        ]
    }

    /// 建立報價測試用的費用，來源固定為其他
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - calculation: 計算方式，預設為比例
    ///   - rateBase: 比例基準，預設為收款金額
    ///   - rounding: 尾數處理方式，預設為不處理
    ///   - value: 數值字串，比例存小數、固定金額存 TWD
    /// - Returns: 套用參數後的費用
    static func makeEntry(
        name: String,
        calculation: FeeCalculation = .rate,
        rateBase: FeeRateBase = .chargedAmount,
        rounding: FeeRounding = .unrounded,
        value: String
    ) -> OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            value: Decimal.literal(value),
            origin: .other
        )
    }

    /// 把預估毛利率格式化成最多一位小數的繁體中文百分比文字，只用來比對數值，不是畫面的字樣 (畫面固定一位小數)
    ///
    /// - Parameter marginPercent: 預估毛利率百分比，0 至 100；沒有時傳 `nil`
    /// - Returns: 百分比文字，例如 `30.1%`；沒有毛利率時為 `nil`
    func percentText(of marginPercent: Decimal?) -> String? {
        guard let marginPercent else {
            return nil
        }
        let ratio = NSDecimalNumber(decimal: marginPercent / 100).doubleValue
        let locale = AppLanguage.traditionalChinese.locale
        return ratio.formatted(.percentUpToOneFractionDigit(locale: locale))
    }
}
