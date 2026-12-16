//
//  MonthOverMonthFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MonthOverMonthFormatStyle` 的單元測試
struct MonthOverMonthFormatStyleTests {

    /// 驗證有比值時顯示箭頭與絕對值百分比，零視為上升，沒有比值時顯示「— MoM」
    ///
    /// - Parameter scenario: 地區、月變化比值與預期文字
    @Test(arguments: [
        Scenario(localeIdentifier: "en_US", delta: nil, expected: "— MoM"),
        Scenario(localeIdentifier: "en_US", delta: 0, expected: "↑ 0.0% MoM"),
        Scenario(localeIdentifier: "zh_TW", delta: 0.243, expected: "↑ 24.3% MoM"),
        Scenario(localeIdentifier: "en_US", delta: -0.5, expected: "↓ 50.0% MoM"),
    ])
    func monthOverMonth_箭頭百分比_依方向顯示箭頭或佔位(scenario: Scenario) {
        // Given
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = MonthOverMonthFormatStyle
            .monthOverMonth(.arrowPercent, locale: locale)
            .format(scenario.delta)

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證有比值時顯示一位小數百分比，正數與零加正號，沒有比值時顯示「— MoM」
    ///
    /// - Parameter scenario: 地區、月變化比值與預期文字
    @Test(arguments: [
        Scenario(localeIdentifier: "en_US", delta: nil, expected: "— MoM"),
        Scenario(localeIdentifier: "en_US", delta: 0.182, expected: "+18.2% MoM"),
        Scenario(localeIdentifier: "en_US", delta: -0.123, expected: "-12.3% MoM"),
        Scenario(localeIdentifier: "en_US", delta: 0, expected: "+0.0% MoM"),
    ])
    func monthOverMonth_正負百分比_顯示符號與百分比或佔位(scenario: Scenario) {
        // Given
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = MonthOverMonthFormatStyle
            .monthOverMonth(.signedPercent, locale: locale)
            .format(scenario.delta)

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證有比值時換算為一位小數百分點並顯示正負號，沒有比值時顯示「— MoM」
    ///
    /// - Parameter scenario: 地區、月變化比值與預期文字
    @Test(arguments: [
        Scenario(localeIdentifier: "zh_TW", delta: nil, expected: "— MoM"),
        Scenario(localeIdentifier: "en_US", delta: 0.024, expected: "+2.4 pt MoM"),
        Scenario(localeIdentifier: "en_US", delta: -0.012, expected: "-1.2 pt MoM"),
        Scenario(localeIdentifier: "zh_TW", delta: 0, expected: "+0.0 pt MoM"),
    ])
    func monthOverMonth_正負百分點_顯示符號與百分點或佔位(scenario: Scenario) {
        // Given
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = MonthOverMonthFormatStyle
            .monthOverMonth(.signedPoints, locale: locale)
            .format(scenario.delta)

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension MonthOverMonthFormatStyleTests {

    /// 月比較格式的測試資料
    struct Scenario: Sendable {

        /// 格式化使用的地區識別碼
        let localeIdentifier: String

        /// 月變化比值，沒有上月資料時為 `nil`
        let delta: Decimal?

        /// 預期的月比較文字
        let expected: String
    }
}
