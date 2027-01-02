//
//  CampaignReminderFeedback.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedPresentation
import Foundation

/// 行事曆上的訂購提醒改好之後的成功提示，短暫顯示後自動消失
struct CampaignReminderFeedback: Equatable, Sendable {

    // MARK: - Properties

    /// 第幾次提示；連續兩次的種類相同時，依它分辨是新的一次
    let sequence: Int32

    /// 完成的改變
    let change: Change
}

// MARK: - Init

extension CampaignReminderFeedback {

    /// 由共用模組的提示建立
    ///
    /// - Parameter feedback: 共用模組的成功提示
    init(_ feedback: SharedPresentation.campaigns.CampaignReminderFeedback) {
        switch feedback.change {
        case .ADDED:
            self.init(sequence: feedback.sequence, change: .added)

        case .UPDATED:
            self.init(sequence: feedback.sequence, change: .updated)

        case .REMOVED:
            self.init(sequence: feedback.sequence, change: .removed)
        }
    }
}

// MARK: - Nested Types

extension CampaignReminderFeedback {

    /// 對行事曆上的提醒完成的改變
    enum Change: Equatable, Sendable {

        /// 加入新的提醒
        case added

        /// 以新的名稱或時間取代原本的提醒
        case updated

        /// 移除提醒
        case removed
    }
}

// MARK: - Computed Properties

extension CampaignReminderFeedback {

    /// 畫面底部短暫顯示的提示
    var toast: BLToastMessage {
        BLToastMessage(
            sequence: sequence,
            text: message,
            accessibilityIdentifier: BLAccessibilityID.Campaigns.reminderFeedback
        )
    }

    /// 提示的文字
    var message: LocalizedStringResource {
        switch change {
        case .added:
            "campaigns.reminder.message.added"

        case .updated:
            "campaigns.reminder.message.updated"

        case .removed:
            "campaigns.reminder.message.removed"
        }
    }
}
