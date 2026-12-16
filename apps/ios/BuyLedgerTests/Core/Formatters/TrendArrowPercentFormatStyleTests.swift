//
//  TrendArrowPercentFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `TrendArrowPercentFormatStyle` 的單元測試
struct TrendArrowPercentFormatStyleTests {

    /// 驗證箭頭依比值的正負決定，零視為上升，箭頭與一位小數的絕對值百分比間隔一格
    ///
    /// - Parameter scenario: 地區、比值與預期文字
    @Test(arguments: [
        Scenario(localeIdentifier: "zh_TW", ratio: 1.5, expected: "↑ 150.0%"),
        Scenario(localeIdentifier: "zh_TW", ratio: 0.5, expected: "↑ 50.0%"),
        Scenario(localeIdentifier: "zh_TW", ratio: 0, expected: "↑ 0.0%"),
        Scenario(localeIdentifier: "zh_TW", ratio: -1, expected: "↓ 100.0%"),
        Scenario(localeIdentifier: "en_US", ratio: -1, expected: "↓ 100.0%"),
    ])
    func trendArrowPercent_各地區與比值_顯示箭頭與絕對值百分比(scenario: Scenario) {
        // Given
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = scenario.ratio.formatted(.trendArrowPercent(locale: locale))

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension TrendArrowPercentFormatStyleTests {

    /// 趨勢比值格式的測試資料
    struct Scenario: Sendable {

        /// 格式化使用的地區識別碼
        let localeIdentifier: String

        /// 用於判斷箭頭方向及換算百分比的比值
        let ratio: Decimal

        /// 預期的箭頭與百分比文字
        let expected: String
    }
}
