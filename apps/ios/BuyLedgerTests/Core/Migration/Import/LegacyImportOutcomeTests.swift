//
//  LegacyImportOutcomeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// `LegacyImportOutcome` 的單元測試
struct LegacyImportOutcomeTests {

    /// 驗證共用模組的每一種結果都轉換成同名的結果
    ///
    /// - Parameter name: 共用模組結果的名稱
    /// - Throws: 名稱沒有對應的結果時丟出測試需求失敗
    @Test(arguments: SharedMigration.ImportOutcome.allCases.map(\.description))
    func initOutcome_共用模組的每一種結果_轉換成同名的結果(name: String) throws {
        // Given
        let outcome = try #require(SharedMigration.ImportOutcome(name))
        let words = name.lowercased().split(separator: "_")
        let expected = words[0] + words.dropFirst().map(\.capitalized).joined()

        // When
        let result = LegacyImportOutcome(outcome)

        // Then
        #expect(result.rawValue == expected)
    }

    /// 驗證兩邊的結果一樣多
    @Test
    func allCases_和共用模組比較_數量相同() {
        #expect(LegacyImportOutcome.allCases.count == SharedMigration.ImportOutcome.allCases.count)
    }
}
