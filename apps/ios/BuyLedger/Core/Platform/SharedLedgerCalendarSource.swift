//
//  SharedLedgerCalendarSource.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime

/// 回報裝置目前的時區與週起始日，每次呼叫都重新讀取
final class SharedLedgerCalendarSource: KotlinBase, SharedCapabilities.LedgerCalendarSource {

    // MARK: - Properties

    /// 讀取目前的曆法
    private let readCalendar: ReadCalendar

    // MARK: - Init

    /// 指定讀取曆法的方式，建立時不讀取
    ///
    /// - Parameter readCalendar: 每次呼叫時讀取目前的曆法
    init(readCalendar: @escaping ReadCalendar) {
        self.readCalendar = readCalendar
        super.init()
    }

    // MARK: - Internal Method

    /// 讀取目前的設定
    ///
    /// - Returns: 目前的時區與週起始日
    func current() -> SharedCapabilities.LedgerCalendarSettings {
        let calendar = readCalendar()
        return SharedCapabilities.LedgerCalendarSettings(
            timeZoneId: calendar.timeZone.identifier,
            firstWeekday: Int32(calendar.firstWeekday)
        )
    }
}

// MARK: - Nested Types

extension SharedLedgerCalendarSource {

    /// 讀取目前的曆法
    ///
    /// - Returns: 帶有時區與週起始日的曆法
    typealias ReadCalendar = @Sendable () -> Calendar
}
