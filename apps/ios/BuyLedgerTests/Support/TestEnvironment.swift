//
//  TestEnvironment.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/5/3.
//

import Foundation

/// 為 snapshot 與 unit test 提供可重現的固定時間、行事曆與時區
enum TestEnvironment {

    // MARK: - Properties

    /// 預設使用的固定「現在」時間 (2026-04-30 00:00:00 UTC)
    static let fixedNow = Date(timeIntervalSince1970: 1_777_507_200)
}

// MARK: - Internal Method

extension TestEnvironment {

    /// 建立預設使用的固定行事曆 (`.gregorian` + UTC)
    ///
    /// - Returns: 時區為 UTC 的西曆
    static func fixedCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }
}
