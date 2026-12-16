//
//  QuoteFeatureDisplayTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `QuoteFeature.State` 文案與成本占比的單元測試
struct QuoteFeatureDisplayTests {

    // spectra-scenario: app-localization / Target margin warning formats the limit in code
    // spectra-scenario: app-localization / Target margin warning formats the limit in code / Target margin warning text per language
    /// 驗證可用比例用盡的提示依 App 語言呈現百分比與完整句子，百分比由程式格式化後帶入，不寫死在翻譯裡
    ///
    /// - Parameter scenario: 測試語言與預期提示
    @Test(arguments: [
        LocalizedMessageCase(
            language: .traditionalChinese,
            expected: "目標毛利加上抽成比例必須低於 100% 才能計算建議售價。"
        ),
        LocalizedMessageCase(
            language: .english,
            expected: "The target margin plus the fees charged on the selling price must be below 100% to calculate a suggested price."
        ),
    ])
    func targetMarginLimitMessage_各語言_顯示相符提示(scenario: LocalizedMessageCase) {
        // Given
        let state = QuoteFeature.State()
        let locale = scenario.language.locale

        // When
        let message = state.targetMarginLimitMessage(locale: locale)

        // Then
        #expect(message.key == "quote.calculator.message.availableShareLimitNotice")
        #expect(scenario.language.resolve(message) == scenario.expected)
    }

    /// 驗證預估獲利提示依 App 語言呈現完整句子，獲利金額取整數新台幣、毛利率固定一位小數，兩者由程式格式化後帶入
    ///
    /// - Parameter scenario: 測試語言與預期提示
    @Test(arguments: [
        LocalizedMessageCase(language: .traditionalChinese, expected: "預估獲利 $1,234 · 25.5%"),
        LocalizedMessageCase(language: .english, expected: "Estimated Profit NT$1,234 · 25.5%"),
    ])
    func estimatedProfitMessage_各語言_顯示獲利金額與毛利率(scenario: LocalizedMessageCase) {
        // Given
        let state = QuoteFeature.State()
        let locale = scenario.language.locale

        // When
        let message = state.estimatedProfitMessage(
            profitTWD: 1_234,
            marginPercent: Decimal.literal("25.5"),
            locale: locale
        )

        // Then
        #expect(message.key == "quote.calculator.label.estimatedProfit")
        #expect(scenario.language.resolve(message) == scenario.expected)
    }

    /// 驗證總成本大於一時，占比為項目金額除以 State 的總成本，此例 1,000 除以 4,000 得 0.25
    @Test
    func costShare_總成本大於一_回傳項目占比() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 4_000
        )
        let value: Decimal = 1_000

        // When
        let share = state.costShare(of: value)

        // Then
        #expect(share == 0.25)
    }

    /// 驗證總成本不足一時以一作為分母，項目 0.5 在總成本為零時占比仍為 0.5，避免除以接近零的數
    @Test
    func costShare_總成本不足一_以一作為分母() {
        // Given
        let state = QuoteFeature.State()
        let value: Decimal = 0.5

        // When
        let share = state.costShare(of: value)

        // Then
        #expect(share == 0.5)
    }

    /// 驗證有以收款計算的費用時，占比的分母是含費用的總成本：小計 600 元加 10% 的費用 120 元，總成本 720 元，360 元占 0.5
    @Test
    func costShare_有收款基準費用_分母為含費用的總成本() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 600,
            targetMarginPercent: 40,
            feeEntries: [
                OrderFeeEntry(
                    feeItem: .fixture(name: "平台手續費"),
                    value: Decimal.literal("0.1"),
                    origin: .other
                ),
            ]
        )
        let value: Decimal = 360

        // When
        let share = state.costShare(of: value)

        // Then
        #expect(share == 0.5)
    }

    /// 驗證項目與總成本都為零時，占比回傳 0
    @Test
    func costShare_項目與總成本皆為零_回傳零() {
        // Given
        let state = QuoteFeature.State()
        let value: Decimal = 0

        // When
        let share = state.costShare(of: value)

        // Then
        #expect(share == 0)
    }
}

// MARK: - Nested Types

extension QuoteFeatureDisplayTests {

    /// 本地化提示測試使用的語言與預期字串
    struct LocalizedMessageCase: Sendable {

        /// 測試使用的 App 語言
        let language: AppLanguage

        /// 該語言的完整預期提示
        let expected: String
    }
}
