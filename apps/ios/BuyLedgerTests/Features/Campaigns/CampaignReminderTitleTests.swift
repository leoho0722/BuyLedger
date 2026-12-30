//
//  CampaignReminderTitleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/11.
//

import Testing

@testable import BuyLedger

/// `Campaign` 的單元測試，涵蓋行事曆提醒標題
struct CampaignReminderTitleTests {

    /// 驗證 `Campaign.reminderTitle(name:)` 用引號包住開團名稱，後接「訂購提醒」，讓使用者在行事曆認得是哪一團的提醒
    @Test
    func reminderTitle_開團名稱_引號包住名稱後接訂購提醒() {
        // Given
        let name = "四月團"

        // When
        let title = Campaign.reminderTitle(name: name)

        // Then
        #expect(title == "「四月團」訂購提醒")
    }
}
