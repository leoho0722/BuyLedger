//
//  ProgressCountFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `ProgressCountFormatStyle` 的單元測試
struct ProgressCountFormatStyleTests {

    /// 驗證進度以斜線連接已完成筆數與總筆數，已完成在前，例如 2/5
    @Test
    func progressCount_已完成與總筆數_以斜線連接() {
        // Given
        let count = 2
        let total = 5

        // When
        let text = count.formatted(.progressCount(total: total))

        // Then
        #expect(text == "2/5")
    }

    /// 驗證已完成與總筆數都為零時，進度仍顯示 0/0
    @Test
    func progressCount_沒有項目_顯示零比零() {
        // Given
        let count = 0
        let total = 0

        // When
        let text = count.formatted(.progressCount(total: total))

        // Then
        #expect(text == "0/0")
    }

    /// 驗證四位數的筆數不加千分位分隔，例如 1234/5678
    @Test
    func progressCount_四位數筆數_不加千分位() {
        // Given
        let count = 1_234
        let total = 5_678

        // When
        let text = count.formatted(.progressCount(total: total))

        // Then
        #expect(text == "1234/5678")
    }
}
