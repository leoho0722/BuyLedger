//
//  FormatStyle+ExtensionsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FormatStyle` 便利存取子的單元測試
struct FormatStyleExtensionsTests {

    /// 驗證英文與正體中文環境中的正數、零、負數及大額金額，分別以 NT$ 與 $ 顯示新台幣符號，並保留正負與千分位格式
    ///
    /// - Parameter scenario: 地區識別字、新台幣金額與預期文字
    @Test(arguments: [
        CurrencyFormatCase(localeIdentifier: "en", amount: 1_234, expected: "NT$1,234"),
        CurrencyFormatCase(localeIdentifier: "en", amount: 0, expected: "NT$0"),
        CurrencyFormatCase(localeIdentifier: "en", amount: -567, expected: "-NT$567"),
        CurrencyFormatCase(localeIdentifier: "en", amount: 12_345_678, expected: "NT$12,345,678"),
        CurrencyFormatCase(localeIdentifier: "zh_TW", amount: 1_234, expected: "$1,234"),
        CurrencyFormatCase(localeIdentifier: "zh_TW", amount: 0, expected: "$0"),
        CurrencyFormatCase(localeIdentifier: "zh_TW", amount: -567, expected: "-$567"),
        CurrencyFormatCase(localeIdentifier: "zh_TW", amount: 12_345_678, expected: "$12,345,678"),
    ])
    func twd_各種金額_顯示整數新台幣(scenario: CurrencyFormatCase) {
        // Given
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = scenario.amount.formatted(.twd(locale: locale))

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證正體中文與英文的百分比最多顯示一位小數，整數省略小數位
    ///
    /// - Parameter scenario: App 語言、比例與預期百分比
    @Test(arguments: [
        PercentFormatCase(language: .traditionalChinese, ratio: 0, expected: "0%"),
        PercentFormatCase(language: .traditionalChinese, ratio: 1, expected: "100%"),
        PercentFormatCase(language: .traditionalChinese, ratio: 0.015, expected: "1.5%"),
        PercentFormatCase(language: .traditionalChinese, ratio: 0.1234, expected: "12.3%"),
        PercentFormatCase(language: .english, ratio: 0, expected: "0%"),
        PercentFormatCase(language: .english, ratio: 1, expected: "100%"),
        PercentFormatCase(language: .english, ratio: 0.015, expected: "1.5%"),
        PercentFormatCase(language: .english, ratio: 0.1234, expected: "12.3%"),
    ])
    func percentUpToOneFractionDigit_各語言與比例值_顯示預期百分比(scenario: PercentFormatCase) {
        // Given
        let locale = scenario.language.locale

        // When
        let text = scenario.ratio.formatted(.percentUpToOneFractionDigit(locale: locale))

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證完整年月日依指定的時區判定日期，語系帶民國曆時仍是西曆
    ///
    /// - Parameters:
    ///   - localeIdentifier: 地區識別字
    ///   - timeZone: 判定日期的時區
    ///   - expected: 預期顯示的日期
    @Test(
        arguments: [
            ("zh_TW", TimeZone.gmt, "2026年12月24日"),
            ("zh_TW@calendar=roc", TimeZone.gmt, "2026年12月24日"),
            ("zh_TW", TimeZone(secondsFromGMT: 15 * 3_600) ?? .gmt, "2026年12月25日"),
            ("en_US", TimeZone.gmt, "December 24, 2026"),
        ] as [(String, TimeZone, String)]
    )
    func gregorianLongDate_各種語系與時區_顯示西曆年月日(
        localeIdentifier: String,
        timeZone: TimeZone,
        expected: String
    ) {
        // Given
        let date = Date(timeIntervalSince1970: 1_798_104_615.123)  // 2026-12-24T09:30:15.123Z
        let locale = Locale(identifier: localeIdentifier)

        // When
        let text = date.formatted(.gregorianLongDate(timeZone: timeZone, locale: locale))

        // Then
        #expect(text == expected)
    }
}

// MARK: - Nested Types

extension FormatStyleExtensionsTests {

    /// 新台幣格式的測試資料
    struct CurrencyFormatCase: Sendable {

        /// 測試使用的地區識別字
        let localeIdentifier: String

        /// 要格式化的新台幣金額
        let amount: Decimal

        /// 預期顯示的新台幣文字
        let expected: String
    }

    /// 百分比格式的測試資料
    struct PercentFormatCase: Sendable {

        /// 測試使用的 App 語言
        let language: AppLanguage

        /// 要格式化的比例
        let ratio: Double

        /// 預期顯示的百分比
        let expected: String
    }
}
