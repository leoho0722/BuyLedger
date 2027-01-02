//
//  LegacyReminderLink.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 讀出的一筆開團行事曆提醒
struct LegacyReminderLink: Equatable, Sendable {

    // MARK: - Properties

    /// 開團識別值
    var campaignID: String

    /// 行事曆事件識別碼
    var eventIdentifier: String

    /// 提醒時間
    var reminderTimestamp: Date
}

// MARK: - Init

extension LegacyReminderLink {

    /// 由紀錄轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter record: 行事曆提醒紀錄
    init(_ record: CampaignReminderRecord) {
        campaignID = record.campaignID
        eventIdentifier = record.eventIdentifier
        reminderTimestamp = record.reminderTimestamp
    }
}
