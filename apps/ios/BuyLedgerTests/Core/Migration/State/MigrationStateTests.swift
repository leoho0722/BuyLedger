//
//  MigrationStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `MigrationState` 判斷 SwiftData 是否退役的單元測試
struct MigrationStateTests {

    /// 驗證退役的紀錄只在晚於改回以 SwiftData 為主的時間時有效，早於最近一次切換或比對時要重新寫入
    ///
    /// - Parameter example: 狀態檔的時間與預期的判斷
    @Test(arguments: [
        RetirementExample(
            testDescription: "沒有退役的紀錄",
            switchedAt: 1_000,
            isRetired: false,
            isNeeded: true
        ),
        RetirementExample(
            testDescription: "切換的同時退役",
            switchedAt: 1_000,
            retiredAt: 1_000,
            isRetired: true,
            isNeeded: false
        ),
        RetirementExample(
            testDescription: "切換之後的版本才退役",
            switchedAt: 1_000,
            retiredAt: 2_000,
            isRetired: true,
            isNeeded: false
        ),
        RetirementExample(
            testDescription: "退役之後又重新切換",
            switchedAt: 3_000,
            retiredAt: 2_000,
            isRetired: true,
            isNeeded: true
        ),
        RetirementExample(
            testDescription: "退役之後改回以 SwiftData 為主",
            switchedAt: 1_000,
            landedAt: 3_000,
            retiredAt: 2_000,
            isRetired: false,
            isNeeded: true
        ),
        RetirementExample(
            testDescription: "和改回以 SwiftData 為主的時間相同",
            switchedAt: 1_000,
            landedAt: 2_000,
            retiredAt: 2_000,
            isRetired: false,
            isNeeded: true
        ),
        RetirementExample(
            testDescription: "改回之後又切換並退役",
            switchedAt: 4_000,
            landedAt: 3_000,
            retiredAt: 4_000,
            isRetired: true,
            isNeeded: false
        ),
        RetirementExample(
            testDescription: "沒有切換的時間",
            retiredAt: 2_000,
            isRetired: true,
            isNeeded: false
        ),
        RetirementExample(
            testDescription: "退役之前比對過",
            switchedAt: 1_000,
            retiredAt: 2_000,
            lastMatchedAt: 2_000,
            isRetired: true,
            isNeeded: false
        ),
        RetirementExample(
            testDescription: "退役之後又比對過",
            switchedAt: 1_000,
            retiredAt: 2_000,
            lastMatchedAt: 2_001,
            isRetired: true,
            isNeeded: true
        ),
    ])
    func isLegacyStoreRetired_各種時間的先後_只有較新的退役有效(example: RetirementExample) {
        // Given
        let state = MigrationState(
            primaryStore: .shared,
            writerBuild: "",
            hasUnlandedSharedData: true,
            switchedAt: example.switchedAt.map { EpochMilliseconds($0) },
            landedAt: example.landedAt.map { EpochMilliseconds($0) },
            retirement: example.retiredAt.map { time in
                LegacyStoreRetirement(
                    stoppedAt: EpochMilliseconds(time),
                    dataThrough: EpochMilliseconds(time)
                )
            }
        )

        // When
        let isRetired = state.isLegacyStoreRetired
        let isNeeded = state.isRetirementNeeded(
            lastMatchedAt: example.lastMatchedAt.map { EpochMilliseconds($0) }
        )

        // Then
        #expect(isRetired == example.isRetired)
        #expect(isNeeded == example.isNeeded)
    }
}

// MARK: - Nested Types

extension MigrationStateTests {

    /// 狀態檔的一組時間與預期的判斷
    struct RetirementExample: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 最近一次切換的時間
        var switchedAt: Int64?

        /// 最近一次改回以 SwiftData 為主的時間
        var landedAt: Int64?

        /// 退役的時間
        var retiredAt: Int64?

        /// 共用資料庫記錄的兩邊上次相同的時間
        var lastMatchedAt: Int64?

        /// 是否已經退役
        let isRetired: Bool

        /// 以共用資料庫為主時是否要寫入新的退役紀錄
        let isNeeded: Bool
    }
}
