//
//  QuoteFeatureBreakdownTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/16.
//

import Foundation
import Testing

@testable import BuyLedger

/// `QuoteFeature.State` 成本拆解明細的單元測試，驗證逐項列出的金額、標題與色調，以及沒有建議售價時不列出
struct QuoteFeatureBreakdownTests {

    /// 驗證拆解明細逐項列出商品、三種運費與每筆費用，各項金額相加等於顯示的總成本，並帶各自的標題與色調
    ///
    /// 商品 1,000 元、國內運費 60 元、國際運費 100 元、包材費 30 元與 2% 的金流手續費，
    /// 建議售價 1,750 元時金流手續費為 35 元，總成本為 1,225 元
    ///
    /// - Throws: 沒有建議售價、拆解明細為 `nil` 時由 `#require` 丟出
    @Test
    func breakdownItems_有國內運費與費用_逐項列出且相加等於總成本() throws {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            domesticShippingTWD: 60,
            internationalShippingTWD: 100,
            targetMarginPercent: 30,
            feeEntries: [
                .fixture(name: "金流手續費", value: Decimal.literal("0.02")),
                .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
            ]
        )

        // When
        let breakdown = state.breakdownItems

        // Then
        let items = try #require(breakdown)
        #expect(
            items.map(\.id) == [
                "itemCost",
                "domesticShipping",
                "internationalShipping",
                "foreignDomesticShipping",
                "fee:包材費",
                "fee:金流手續費",
            ]
        )
        #expect(items.map(\.value) == [1_000, 60, 100, 0, 30, 35])
        #expect(
            items.map(\.title) == [
                .catalog("orders.detail.label.itemCost"),
                .catalog("quote.calculator.label.domesticShipping"),
                .catalog("orders.detail.label.internationalShipping"),
                .catalog("quote.calculator.label.localShipping"),
                .verbatim("包材費"),
                .verbatim("金流手續費"),
            ]
        )
        #expect(items.map(\.tone) == [.accent, .indigo, .purple, .teal, .orange, .pink])
        #expect(items.map(\.value).reduce(0, +) == 1_225)
        #expect(state.displayedTotalCostTWD == 1_225)
    }

    /// 驗證來源國當地運費以匯率折成新台幣後列在拆解明細，5,000 韓元以每韓元 8 元折算為 40,000 元
    ///
    /// - Throws: 沒有建議售價、拆解明細為 `nil` 時由 `#require` 丟出
    @Test
    func breakdownItems_含來源國當地運費_列出折算後的新台幣金額() throws {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 123),
            base: .twd,
            rates: [
                .twd: 1,
                .krw: Decimal(sign: .plus, exponent: -3, significand: 125),
            ]
        )
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: snapshot),
            foreignDomesticShipping: 5_000,
            feeEntries: []
        )

        // When
        let breakdown = state.breakdownItems

        // Then
        let items = try #require(breakdown)
        #expect(
            items.map(\.id) == [
                "itemCost",
                "domesticShipping",
                "internationalShipping",
                "foreignDomesticShipping",
            ]
        )
        #expect(items.map(\.value) == [0, 0, 0, 40_000])
        #expect(items.map(\.tone) == [.accent, .indigo, .purple, .teal])
    }

    /// 驗證四筆費用依明細順序輪流使用橘、粉紅、黃，第四筆回到橘，商品與三種運費維持各自的色調
    ///
    /// - Throws: 沒有建議售價、拆解明細為 `nil` 時由 `#require` 丟出
    @Test
    func breakdownItems_四筆費用_依明細順序輪流使用橘粉紅黃再橘() throws {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            feeEntries: [
                .fixture(name: "費用4", calculation: .fixedAmount, value: 4),
                .fixture(name: "費用2", calculation: .fixedAmount, value: 2),
                .fixture(name: "費用1", calculation: .fixedAmount, value: 1),
                .fixture(name: "費用3", calculation: .fixedAmount, value: 3),
            ]
        )

        // When
        let breakdown = state.breakdownItems

        // Then
        let items = try #require(breakdown)
        #expect(
            items.map(\.title) == [
                .catalog("orders.detail.label.itemCost"),
                .catalog("quote.calculator.label.domesticShipping"),
                .catalog("orders.detail.label.internationalShipping"),
                .catalog("quote.calculator.label.localShipping"),
                .verbatim("費用1"),
                .verbatim("費用2"),
                .verbatim("費用3"),
                .verbatim("費用4"),
            ]
        )
        #expect(items.prefix(4).map(\.tone) == [.accent, .indigo, .purple, .teal])
        #expect(items.suffix(4).map(\.tone) == [.orange, .pink, .yellow, .orange])
    }

    /// 驗證可用比例用盡時沒有建議售價，收款基準的費用金額算不出來，拆解明細改為沒有而不列任何數字
    ///
    /// 5% 與 2% 的收款費用加上 93% 的目標毛利，剛好用完全部比例
    @Test
    func breakdownItems_可用比例用盡_沒有明細() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            targetMarginPercent: 93,
            feeEntries: [
                .fixture(name: "平台手續費", value: Decimal.literal("0.05")),
                .fixture(name: "金流手續費", value: Decimal.literal("0.02")),
            ]
        )

        // When
        let breakdown = state.breakdownItems

        // Then
        #expect(breakdown == nil)
    }
}
