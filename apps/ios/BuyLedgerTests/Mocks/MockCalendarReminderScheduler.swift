//
//  MockCalendarReminderScheduler.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 固定回報已授權、建立與移除都成功的行事曆提醒能力
final class MockCalendarReminderScheduler: KotlinBase,
    SharedCapabilities.CalendarReminderScheduler {

    // MARK: - Internal Method

    /// 固定回報已授權
    ///
    /// - Returns: 已授權
    func access() -> SharedCapabilities.CalendarAccess {
        .GRANTED
    }

    /// 固定回報授權
    ///
    /// - Returns: 已授權
    func requestAccess() async throws -> SharedCapabilities.CalendarAccess {
        .GRANTED
    }

    /// 固定回報建立成功
    ///
    /// - Parameter reminder: 不使用
    /// - Returns: 固定的事件識別碼
    func addReminder(
        reminder: SharedCapabilities.CalendarReminder
    ) async throws -> any SharedCapabilities.CalendarReminderCreation {
        SharedCapabilities.CalendarReminderCreation.Created(eventIdentifier: "test-event")
    }

    /// 固定回報移除成功
    ///
    /// - Parameters:
    ///   - campaignId: 不使用
    ///   - eventIdentifier: 不使用
    /// - Returns: `true`
    func removeReminder(campaignId: String, eventIdentifier: String) async throws -> Bool {
        true
    }
}
