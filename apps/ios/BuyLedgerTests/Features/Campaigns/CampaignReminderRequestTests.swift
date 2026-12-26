//
//  CampaignReminderRequestTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `CampaignReminderRequest` 的單元測試，涵蓋由表單或詳情收到、再交回清單時內容不變
@MainActor
struct CampaignReminderRequestTests {

    /// 驗證儲存後的提醒要求逐欄保留，轉回共用模組的型別再讀一次仍相同，時間以毫秒原樣保留
    ///
    /// - Parameter previousName: 儲存前的名稱；新增時為 `nil`
    @Test("儲存後的提醒要求來回轉換後相同", arguments: ["三月日本團", nil])
    func init_儲存後的提醒要求_來回轉換後相同(previousName: String?) {
        // Given
        let shared = SharedPresentation.campaigns.CampaignReminderRequest.Saved(
            campaignId: "C1",
            campaignName: "四月韓國團",
            previousName: previousName,
            wantsReminder: true,
            reminderEpochMillis: 1_777_712_400_123
        )

        // When
        let request = CampaignReminderRequest(shared)
        let returned = CampaignReminderRequest(request.sharedReminderRequest)

        // Then
        #expect(
            request == .saved(
                campaignID: "C1",
                campaignName: "四月韓國團",
                previousName: previousName,
                wantsReminder: true,
                reminderEpochMillis: 1_777_712_400_123
            )
        )
        #expect(returned == request)
    }

    /// 驗證刪除後事件沒有移除的要求保留開團識別值，來回轉換後相同
    @Test("事件沒有移除的要求來回轉換後相同")
    func init_事件沒有移除的要求_來回轉換後相同() {
        // Given
        let shared = SharedPresentation.campaigns.CampaignReminderRequest.RemovalFailed(
            campaignId: "C1"
        )

        // When
        let request = CampaignReminderRequest(shared)
        let returned = CampaignReminderRequest(request.sharedReminderRequest)

        // Then
        #expect(request == .removalFailed(campaignID: "C1"))
        #expect(returned == request)
    }
}
