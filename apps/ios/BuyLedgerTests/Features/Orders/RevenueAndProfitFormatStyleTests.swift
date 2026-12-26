//
//  RevenueAndProfitFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `RevenueAndProfitFormatStyle` 的單元測試
struct RevenueAndProfitFormatStyleTests {

    /// 驗證朗讀文字以一格空白連接兩筆新台幣金額，獲利前顯示正負號，零也顯示正號，沒有金額的一項顯示「—」
    ///
    /// - Parameter scenario: 地區、金額與預期的朗讀文字
    @Test(arguments: [
        Scenario(
            localeIdentifier: "en_US",
            revenue: 1_000,
            profit: 200,
            expected: "NT$1,000 +NT$200"
        ),
        Scenario(
            localeIdentifier: "en_US",
            revenue: 1_000,
            profit: -567,
            expected: "NT$1,000 -NT$567"
        ),
        Scenario(
            localeIdentifier: "en_US",
            revenue: 500,
            profit: 0,
            expected: "NT$500 +NT$0"
        ),
        Scenario(
            localeIdentifier: "zh_TW",
            revenue: 1_000,
            profit: 200,
            expected: "$1,000 +$200"
        ),
        Scenario(localeIdentifier: "zh_TW", revenue: nil, profit: 200, expected: "— +$200"),
        Scenario(localeIdentifier: "zh_TW", revenue: 1_000, profit: nil, expected: "$1,000 —"),
    ])
    func revenueAndProfit_各地區與獲利_以空格連接收款與帶號獲利(scenario: Scenario) {
        // Given
        let amounts = RevenueAndProfitFormatStyle.Amounts(
            revenue: scenario.revenue,
            profit: scenario.profit
        )
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = RevenueAndProfitFormatStyle.revenueAndProfit(locale: locale).format(amounts)

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension RevenueAndProfitFormatStyleTests {

    /// 收款與獲利格式的測試資料
    struct Scenario: Sendable {

        /// 金額格式使用的地區識別碼
        let localeIdentifier: String

        /// 實際收款，沒有金額時為 `nil`
        let revenue: Decimal?

        /// 獲利，沒有金額時為 `nil`
        let profit: Decimal?

        /// 預期的收款與帶正負號獲利文字
        let expected: String
    }
}
