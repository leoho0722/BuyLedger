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

    /// 驗證朗讀文字以一格空白連接兩筆新台幣金額，獲利前顯示正負號，零也顯示正號
    ///
    /// - Parameter scenario: 地區、金額與預期的朗讀文字
    @Test(arguments: [
        Scenario(
            localeIdentifier: "en_US",
            chargedAmount: 1_000,
            itemCost: 800,
            expected: "NT$1,000 +NT$200"
        ),
        Scenario(
            localeIdentifier: "en_US",
            chargedAmount: 1_000,
            itemCost: 1_567,
            expected: "NT$1,000 -NT$567"
        ),
        Scenario(
            localeIdentifier: "en_US",
            chargedAmount: 500,
            itemCost: 500,
            expected: "NT$500 +NT$0"
        ),
        Scenario(
            localeIdentifier: "zh_TW",
            chargedAmount: 1_000,
            itemCost: 800,
            expected: "$1,000 +$200"
        ),
    ])
    func revenueAndProfit_各地區與獲利_以空格連接收款與帶號獲利(scenario: Scenario) {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: scenario.itemCost,
            chargedAmount: scenario.chargedAmount
        )
        let summary = order.summary
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = RevenueAndProfitFormatStyle.revenueAndProfit(locale: locale).format(summary)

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

        /// 客戶實付金額，未套用折抵或補款
        let chargedAmount: Decimal

        /// 未計入其他費用的商品成本
        let itemCost: Decimal

        /// 預期的收款與帶正負號獲利文字
        let expected: String
    }
}
