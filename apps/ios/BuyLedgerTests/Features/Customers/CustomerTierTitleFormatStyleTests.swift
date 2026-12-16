//
//  CustomerTierTitleFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CustomerTierTitleFormatStyle` 的單元測試，涵蓋分級本地化與原文呈現
struct CustomerTierTitleFormatStyleTests {

    /// 驗證三種分級在指定地區下顯示本地化名稱，VIP 維持原文
    ///
    /// - Parameter scenario: 分級、地區與完整預期文字
    @Test(arguments: [
        Scenario(tier: .new, locale: Locale(identifier: "zh_TW"), expectedText: "新客"),
        Scenario(tier: .regular, locale: Locale(identifier: "zh_TW"), expectedText: "常客"),
        Scenario(tier: .vip, locale: Locale(identifier: "zh_TW"), expectedText: "VIP"),
        Scenario(tier: .new, locale: Locale(identifier: "en_US"), expectedText: "New"),
        Scenario(tier: .regular, locale: Locale(identifier: "en_US"), expectedText: "Returning"),
        Scenario(tier: .vip, locale: Locale(identifier: "en_US"), expectedText: "VIP"),
    ])
    func customerTierTitle_各分級與兩種地區_回傳完整名稱(scenario: Scenario) {
        // Given
        let style = CustomerTierTitleFormatStyle.customerTierTitle(locale: scenario.locale)

        // When
        let title = style.format(scenario.tier)

        // Then
        #expect(title == scenario.expectedText)
    }
}

// MARK: - Nested Types

extension CustomerTierTitleFormatStyleTests {

    /// 客戶分級的地區設定與字面值預期
    struct Scenario: Sendable {

        /// 要顯示的客戶分級
        let tier: CustomerTier

        /// 分級名稱使用的地區設定
        let locale: Locale

        /// 該地區下的完整預期文字
        let expectedText: String
    }
}
