//
//  SharedRecordDecoder+ReminderLink.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData
import Foundation

// MARK: - Internal Method

extension SharedRecordDecoder {

    /// 轉換開團的提醒
    ///
    /// - Parameter link: 共用模組交出的提醒
    /// - Returns: 行事曆事件與提醒時間，不含開團編號
    func decode(_ link: SharedData.RawReminderLink) -> CampaignReminderLink {
        CampaignReminderLink(
            eventIdentifier: link.eventIdentifier,
            reminderTimestamp: EpochMilliseconds(link.reminderEpochMillis).date
        )
    }
}
