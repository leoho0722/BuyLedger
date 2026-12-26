//
//  StubLedgerCalendarSource.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 固定回報指定時區與每週第一天的曆法能力，沒有指定時是台北時區、週日起始
final class StubLedgerCalendarSource: KotlinBase, SharedCapabilities.LedgerCalendarSource {

    // MARK: - Properties

    /// 時區的 IANA 名稱
    private let timeZoneID: String

    /// 每週第一天，1 是週日
    private let firstWeekday: Int32

    // MARK: - Init

    /// 指定要回報的設定
    ///
    /// - Parameters:
    ///   - timeZoneID: 時區的 IANA 名稱
    ///   - firstWeekday: 每週第一天，1 是週日
    init(timeZoneID: String = "Asia/Taipei", firstWeekday: Int32 = 1) {
        self.timeZoneID = timeZoneID
        self.firstWeekday = firstWeekday
        super.init()
    }

    // MARK: - Internal Method

    /// 回傳固定的設定
    ///
    /// - Returns: 建立時指定的時區與每週第一天
    func current() -> SharedCapabilities.LedgerCalendarSettings {
        SharedCapabilities.LedgerCalendarSettings(
            timeZoneId: timeZoneID,
            firstWeekday: firstWeekday
        )
    }
}
