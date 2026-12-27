//
//  LegacyStoreRetirementTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `LegacyStoreRetirement` 的單元測試
struct LegacyStoreRetirementTests {

    /// 驗證停止寫回的同時退役；資料日期不會晚於停止寫回的時間，較早時代表 SwiftData 可能少了最後幾筆
    ///
    /// - Parameters:
    ///   - dataThrough: 判斷出的資料日期，停止寫回的時間是 2000
    ///   - expectedDataThrough: 預期記下的資料日期
    ///   - isBehind: SwiftData 是否可能少了最後幾筆
    @Test(arguments: [(1_999, 1_999, true), (2_000, 2_000, false), (2_001, 2_000, false)])
    func init_各種資料日期_不晚於停止寫回的時間(
        dataThrough: Int64,
        expectedDataThrough: Int64,
        isBehind: Bool
    ) {
        // Given
        let stoppedAt = EpochMilliseconds(2_000)

        // When
        let retirement = LegacyStoreRetirement(
            stoppedAt: stoppedAt,
            dataThrough: EpochMilliseconds(dataThrough)
        )

        // Then
        #expect(retirement.writeBackStoppedAt == stoppedAt)
        #expect(retirement.retiredAt == stoppedAt)
        #expect(retirement.dataThrough == EpochMilliseconds(expectedDataThrough))
        #expect(retirement.isLegacyStoreBehind == isBehind)
    }
}
