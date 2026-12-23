//
//  EpochMillisecondsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation
import Testing

@testable import BuyLedger

/// `EpochMilliseconds` 的單元測試，涵蓋捨去規則與來回轉換
struct EpochMillisecondsTests {

    /// 驗證不滿一毫秒的部分向下捨去，早於 epoch 的日期也往較早的方向捨去
    ///
    /// - Parameters:
    ///   - seconds: 自 Unix epoch 起算的秒數
    ///   - expected: 預期的毫秒數
    @Test(arguments: [
        (1_700_000_000.1239, 1_700_000_000_123),
        (-0.0005, -1),
        (0, 0),
    ] as [(TimeInterval, Int64)])
    func initDate_含不滿一毫秒的日期_向下捨去(seconds: TimeInterval, expected: Int64) {
        // Given
        let date = Date(timeIntervalSince1970: seconds)

        // When
        let milliseconds = EpochMilliseconds(date)

        // Then
        #expect(milliseconds.value == expected)
    }

    // spectra-scenario: financial-formula-parity / A millisecond value survives a round trip
    /// 驗證連續一萬個毫秒值轉成日期再轉回後都不變
    @Test
    func date_連續一萬個毫秒值_來回轉換不變() {
        // Given
        let values = (0..<10_000).map { Int64(1_700_000_000_000) + Int64($0) }

        // When
        let restored = values.map { EpochMilliseconds(EpochMilliseconds($0).date).value }

        // Then
        #expect(restored == values)
    }

    /// 驗證字面值依時差換算成毫秒
    @Test
    func initStringLiteral_含時差的字面值_換算成毫秒() {
        // Given

        // When
        let milliseconds: EpochMilliseconds = "2026-04-01T00:00:00.001+08:00"

        // Then
        #expect(milliseconds.value == 1_774_972_800_001)
    }
}
