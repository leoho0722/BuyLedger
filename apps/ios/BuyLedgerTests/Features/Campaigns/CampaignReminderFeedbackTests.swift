//
//  CampaignReminderFeedbackTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `CampaignReminderFeedback` 的單元測試，涵蓋共用模組的對映與兩種語言的文字
struct CampaignReminderFeedbackTests {

    // spectra-scenario: campaign-calendar-reminder / Each completed reminder change is confirmed
    /// 驗證共用模組的每一種改變各有自己的文字，序號照原樣帶過來
    ///
    /// - Parameter scenario: 改變與預期的文字
    @Test("每一種提醒的改變各有自己的文字", arguments: FeedbackScenario.all)
    func message_每一種改變_中英文各有說明(scenario: FeedbackScenario) {
        // When
        let feedback = CampaignReminderFeedback(
            SharedPresentation.campaigns.CampaignReminderFeedback(
                sequence: 7,
                change: scenario.makeSharedChange()
            )
        )

        // Then
        #expect(feedback == CampaignReminderFeedback(sequence: 7, change: scenario.change))
        #expect(AppLanguage.traditionalChinese.resolve(feedback.message) == scenario.chinese)
        #expect(AppLanguage.english.resolve(feedback.message) == scenario.english)
    }

    /// 驗證測試涵蓋共用模組的全部種類
    @Test("測試涵蓋全部種類")
    func sharedChange_共用模組的種類_全部涵蓋() {
        // Then
        #expect(
            FeedbackScenario.all.count
                == SharedPresentation.campaigns.CampaignReminderChange.allCases.count
        )
    }
}

// MARK: - Nested Types

extension CampaignReminderFeedbackTests {

    /// 一種改變與預期的文字
    struct FeedbackScenario: Sendable {

        /// 全部的改變
        static let all = [
            Self(
                makeSharedChange: { .ADDED },
                change: .added,
                chinese: "已將訂購提醒加入行事曆。",
                english: "Order reminder added to Calendar."
            ),
            Self(
                makeSharedChange: { .UPDATED },
                change: .updated,
                chinese: "已更新行事曆上的訂購提醒。",
                english: "Order reminder updated in Calendar."
            ),
            Self(
                makeSharedChange: { .REMOVED },
                change: .removed,
                chinese: "已從行事曆移除訂購提醒。",
                english: "Order reminder removed from Calendar."
            ),
        ]

        /// 建立共用模組的改變；匯出的型別不是 `Sendable`，不能直接保存
        let makeSharedChange: @Sendable () -> SharedPresentation.campaigns.CampaignReminderChange

        /// 對映後的改變
        let change: CampaignReminderFeedback.Change

        /// 正體中文的文字
        let chinese: String

        /// 英文的文字
        let english: String
    }
}
