//
//  ParityReminderLink.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 對照檔內的行事曆提醒
struct ParityReminderLink: Codable, Sendable {

    // MARK: - Properties

    /// 開團識別碼
    var campaignID: String

    /// 行事曆事件的識別碼
    var eventIdentifier: String

    /// 提醒時間
    var reminderTimestampEpochMillis: EpochMilliseconds
}
