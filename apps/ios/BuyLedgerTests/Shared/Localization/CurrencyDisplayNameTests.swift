//
//  CurrencyDisplayNameTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/19.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CurrencyDisplayName` 的單元測試，涵蓋選擇器的幣別標題與搜尋關鍵字
struct CurrencyDisplayNameTests {

    /// 驗證 `zh-Hant-TW` 地區搜尋 TWD 時，回傳本地化名稱「新台幣」
    @Test
    func optionLabeling_搜尋關鍵字在正體中文地區_回傳本地化名稱() {
        // Given
        let code = "TWD"
        let locale = Locale(identifier: "zh-Hant-TW")

        // When
        let keywords = CurrencyDisplayName(locale: locale).optionLabeling().searchKeywords(code)

        // Then
        #expect(keywords == "新台幣")
    }

    /// 驗證 `en` 地區搜尋 TWD 時，回傳英文名稱 New Taiwan Dollar
    @Test
    func optionLabeling_搜尋關鍵字在英文地區_回傳本地化名稱() {
        // Given
        let code = "TWD"
        let locale = Locale(identifier: "en")

        // When
        let keywords = CurrencyDisplayName(locale: locale).optionLabeling().searchKeywords(code)

        // Then
        #expect(keywords == "New Taiwan Dollar")
    }

    /// 驗證搜尋未知幣別 (如 ZZZ) 時回傳空字串
    @Test
    func optionLabeling_搜尋關鍵字的幣別未知_回傳空字串() {
        // Given
        let code = "ZZZ"
        let locale = Locale(identifier: "en")

        // When
        let keywords = CurrencyDisplayName(locale: locale).optionLabeling().searchKeywords(code)

        // Then
        #expect(keywords.isEmpty)
    }

    /// 驗證 `zh-Hant-TW` 地區的選項標題把 TWD 顯示為本地化名稱「新台幣」
    @Test
    func optionLabeling_標題在正體中文地區_顯示本地化名稱() {
        // Given
        let code = "TWD"
        let locale = Locale(identifier: "zh-Hant-TW")

        // When
        let title = CurrencyDisplayName(locale: locale).optionLabeling().displayName(code)

        // Then
        #expect(title == "新台幣")
    }

    /// 驗證 `en` 地區的選項標題把 TWD 顯示為幣別代碼
    @Test
    func optionLabeling_標題在英文地區_顯示幣別代碼() {
        // Given
        let code = "TWD"
        let locale = Locale(identifier: "en")

        // When
        let title = CurrencyDisplayName(locale: locale).optionLabeling().displayName(code)

        // Then
        #expect(title == "TWD")
    }
}
