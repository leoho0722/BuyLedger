//
//  Optional+ExtensionsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `Optional` 格式化擴充的單元測試
struct OptionalExtensionsTests {

    /// 驗證有值時照指定樣式顯示，沒有值時顯示「—」而不是 0
    ///
    /// - Parameters:
    ///   - amount: 要顯示的金額
    ///   - expected: 預期文字
    @Test(
        "有值時照樣式顯示，沒有值時顯示佔位符號",
        arguments: zip([Decimal(1_200), nil], ["$1,200", "—"])
    )
    func formatted_可選金額_沒有值時顯示佔位符號(amount: Decimal?, expected: String) {
        // Given
        let style = Decimal.FormatStyle.Currency.twd(locale: AppLanguage.traditionalChinese.locale)

        // When
        let text = amount.formatted(.optionalPlaceholder(style))

        // Then
        #expect(text == expected)
    }
}
