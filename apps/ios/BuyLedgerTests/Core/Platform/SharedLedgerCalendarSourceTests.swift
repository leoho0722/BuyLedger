//
//  SharedLedgerCalendarSourceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `SharedLedgerCalendarSource` 回報時區與週起始日的單元測試
struct SharedLedgerCalendarSourceTests {

    /// 驗證每次呼叫都讀目前的曆法，時區與週起始日改變後回傳新值
    ///
    /// - Throws: 找不到測試用時區時丟出錯誤
    @Test("時區與週起始日改變後回傳新值")
    func current_曆法改變_回傳新值() throws {
        // Given
        let taipei = try #require(TimeZone(identifier: "Asia/Taipei"))
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let calendar = LockIsolated(Calendar(identifier: .gregorian))
        calendar.withValue {
            $0.timeZone = taipei
            $0.firstWeekday = 1
        }
        let source = SharedLedgerCalendarSource {
            calendar.value
        }

        // When
        let before = source.current()
        calendar.withValue {
            $0.timeZone = tokyo
            $0.firstWeekday = 2
        }
        let after = source.current()

        // Then
        #expect(before.timeZoneId == "Asia/Taipei")
        #expect(before.firstWeekday == 1)
        #expect(after.timeZoneId == "Asia/Tokyo")
        #expect(after.firstWeekday == 2)
    }

    /// 驗證建立能力時不讀取曆法
    @Test("建立時不讀取曆法")
    func init_建立能力_不讀取曆法() {
        // Given
        let accessCount = LockIsolated(0)

        // When
        _ = SharedLedgerCalendarSource {
            accessCount.withValue { $0 += 1 }
            return Calendar(identifier: .gregorian)
        }

        // Then
        #expect(accessCount.value == 0)
    }
}
