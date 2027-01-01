//
//  OptionalPlaceholderFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OptionalPlaceholderFormatStyle` 的單元測試，以新台幣金額與百分比樣式當作基底
struct OptionalPlaceholderFormatStyleTests {

    /// 驗證值為 `nil` 時顯示佔位符號「—」，不論 App 語言
    ///
    /// - Parameter localeIdentifier: App 語言對應的 locale 識別字
    @Test(arguments: ["zh_TW", "en_US"])
    func optionalPlaceholder_值為空_顯示佔位符號(localeIdentifier: String) {
        // Given
        let amount: Decimal? = nil
        let locale = Locale(identifier: localeIdentifier)
        let style = OptionalPlaceholderFormatStyle.optionalPlaceholder(
            Decimal.FormatStyle.Currency.twd(locale: locale)
        )

        // When
        let text = style.format(amount)

        // Then
        #expect(text == "—")
    }

    /// 驗證有值時交給基底樣式格式化，結果與基底樣式單獨使用相同，零與負數也照基底樣式顯示
    ///
    /// - Parameter scenario: App 語言的 locale、金額與預期文字
    @Test(arguments: [
        AmountCase(localeIdentifier: "zh_TW", amount: 1_234, expected: "$1,234"),
        AmountCase(localeIdentifier: "en_US", amount: 1_234, expected: "NT$1,234"),
        AmountCase(localeIdentifier: "en_US", amount: 0, expected: "NT$0"),
        AmountCase(localeIdentifier: "en_US", amount: -567, expected: "-NT$567"),
    ])
    func optionalPlaceholder_有值_交給基底樣式格式化(scenario: AmountCase) {
        // Given
        let amount: Decimal? = scenario.amount
        let locale = Locale(identifier: scenario.localeIdentifier)
        let style = OptionalPlaceholderFormatStyle.optionalPlaceholder(
            Decimal.FormatStyle.Currency.twd(locale: locale)
        )

        // When
        let text = style.format(amount)

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證毛利率在兩種 App 語言都顯示一位小數與百分號，整數也保留一位小數，沒有毛利率時顯示「—」
    ///
    /// - Parameter scenario: App 語言、毛利率與預期文字
    @Test("毛利率在各語言顯示一位小數與百分號", arguments: [
        MarginCase(language: .english, margin: Decimal(literal: "0.30382"), expected: "30.4%"),
        MarginCase(language: .english, margin: Decimal(literal: "0.4"), expected: "40.0%"),
        MarginCase(language: .english, margin: Decimal(literal: "-0.0794"), expected: "-7.9%"),
        MarginCase(language: .english, margin: nil, expected: "—"),
        MarginCase(
            language: .traditionalChinese,
            margin: Decimal(literal: "0.30382"),
            expected: "30.4%"
        ),
    ])
    func optionalPlaceholder_毛利率與各語言_顯示一位小數百分比(scenario: MarginCase) {
        // Given
        let locale = scenario.language.locale
        let style = OptionalPlaceholderFormatStyle.optionalPlaceholder(
            Decimal.FormatStyle.Percent(locale: locale).precision(.fractionLength(1))
        )

        // When
        let text = style.format(scenario.margin)

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension OptionalPlaceholderFormatStyleTests {

    /// 一個金額的測試案例：App 語言的 locale、金額與預期文字
    struct AmountCase: Sendable {

        /// App 語言對應的 locale 識別字
        let localeIdentifier: String

        /// 要格式化的金額
        let amount: Decimal

        /// 預期的金額文字
        let expected: String
    }

    /// 一個毛利率的測試案例：App 語言、毛利率與預期文字
    struct MarginCase: Sendable {

        /// App 語言
        let language: AppLanguage

        /// 毛利率，`1` 代表 100%；沒有收款時為 `nil`
        let margin: Decimal?

        /// 預期的毛利率文字
        let expected: String
    }
}
