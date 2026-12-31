//
//  LeadingMinusFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LeadingMinusFormatStyle` 的單元測試
struct LeadingMinusFormatStyleTests {

    /// 驗證正數或零金額經基底樣式格式化後，都在幣別符號前加上減號
    ///
    /// - Parameter scenario: 地區、金額與預期文字
    @Test(arguments: [
        Scenario(localeIdentifier: "en_US", amount: 567, expected: "-NT$567"),
        Scenario(localeIdentifier: "en_US", amount: 0, expected: "-NT$0"),
        Scenario(localeIdentifier: "zh_TW", amount: 0, expected: "-$0"),
    ])
    func leadingMinus_正數與零金額_在基底樣式輸出前加減號(scenario: Scenario) {
        // Given
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = LeadingMinusFormatStyle(.twd(locale: locale)).format(scenario.amount)

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension LeadingMinusFormatStyleTests {

    /// 前置減號格式的測試資料
    struct Scenario: Sendable {

        /// 基底新台幣格式使用的地區識別碼
        let localeIdentifier: String

        /// 交給基底樣式的新台幣金額
        let amount: Decimal

        /// 預期加上前置減號的新台幣文字
        let expected: String
    }
}
