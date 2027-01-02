//
//  CurrencyCodeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CurrencyCode` 的單元測試，涵蓋內建常數與單一字串的編碼
struct CurrencyCodeTests {

    /// 驗證內建幣別常數的代碼，共用模組與後端使用相同的字串
    @Test
    func rawValue_內建幣別常數_等於幣別代碼字面值() {
        // Given
        let currencies: [CurrencyCode] = [.twd, .krw, .jpy, .usd, .cny]

        // When
        let rawValues = currencies.map(\.rawValue)

        // Then
        #expect(rawValues == ["TWD", "KRW", "JPY", "USD", "CNY"])
    }

    /// 驗證幣別代碼編碼成單一字串，再解碼後相同
    ///
    /// - Throws: 編碼或解碼失敗時丟出錯誤
    @Test
    func codable_幣別代碼_以單一字串來回轉換() throws {
        // Given
        let currency = CurrencyCode(rawValue: "JPY")

        // When
        let data = try JSONEncoder().encode(currency)
        let decoded = try JSONDecoder().decode(CurrencyCode.self, from: data)

        // Then
        #expect(String(decoding: data, as: UTF8.self) == #""JPY""#)
        #expect(decoded == currency)
    }
}
