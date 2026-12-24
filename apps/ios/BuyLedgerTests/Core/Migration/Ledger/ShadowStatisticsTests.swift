//
//  ShadowStatisticsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `ShadowStatistics` 的單元測試
struct ShadowStatisticsTests {

    /// 驗證影子期的天數只算滿 24 小時的，系統時間往回調時為 0
    ///
    /// - Parameters:
    ///   - elapsedSeconds: 開始之後經過的秒數
    ///   - expectedDays: 預期的天數
    @Test(arguments: [(0, 0), (86_399, 0), (86_400, 1), (302_400, 3), (-172_800, 0)])
    func elapsedDays_各種經過時間_只算整天(elapsedSeconds: Double, expectedDays: Int) {
        // Given
        let startTime = MigrationTestDevice.launchTime
        let statistics = ShadowStatistics(startedAt: EpochMilliseconds(startTime))

        // When
        let days = statistics.elapsedDays(at: startTime.addingTimeInterval(elapsedSeconds + 0.001))

        // Then
        #expect(days == expectedDays)
    }

    /// 驗證影子期還沒開始時沒有天數
    @Test
    func elapsedDays_還沒開始_沒有天數() {
        // Given
        let statistics = ShadowStatistics()

        // When
        let days = statistics.elapsedDays(at: MigrationTestDevice.launchTime)

        // Then
        #expect(days == nil)
    }
}
