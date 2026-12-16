//
//  CurrencyNameFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CurrencyNameFormatStyle` 的單元測試
struct CurrencyNameFormatStyleTests {

    /// 驗證正體中文顯示查到的幣別名稱，英文或查無名稱時原樣顯示輸入的代碼
    ///
    /// - Parameter scenario: 地區、幣別代碼與預期文字
    @Test(arguments: [
        Scenario(localeIdentifier: "zh_TW", code: "TWD", expected: "新台幣"),
        Scenario(localeIdentifier: "en_US", code: "TWD", expected: "TWD"),
        Scenario(localeIdentifier: "zh_TW", code: "ZZZ", expected: "ZZZ"),
        Scenario(localeIdentifier: "zh_TW", code: "", expected: ""),
    ])
    func currencyName_各地區與幣別代碼_顯示對應名稱或原始代碼(scenario: Scenario) {
        // Given
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = scenario.code.formatted(.currencyName(locale: locale))

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension CurrencyNameFormatStyleTests {

    /// 幣別名稱格式的測試資料
    struct Scenario: Sendable {

        /// 格式化使用的地區識別碼
        let localeIdentifier: String

        /// 要格式化的幣別代碼
        let code: String

        /// 預期的幣別名稱或原始代碼
        let expected: String
    }
}
