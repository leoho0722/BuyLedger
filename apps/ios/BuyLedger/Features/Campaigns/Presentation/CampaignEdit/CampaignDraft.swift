//
//  CampaignDraft.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團表單正在輸入的內容
struct CampaignDraft: Equatable, Sendable {

    // MARK: - Properties

    /// 開團名稱
    let name: String

    /// 開團日期
    let openDate: Date

    /// 結單日期
    let closeDate: Date

    /// 是否仍在收單
    let status: CampaignStatus

    /// 備註
    let notes: String

    /// 是否要有訂購提醒
    let wantsReminder: Bool

    /// 訂購提醒的時間
    let reminderTimestamp: Date
}

// MARK: - Init

extension CampaignDraft {

    /// 由共用模組的表單內容建立
    ///
    /// - Parameter draft: 共用模組的表單內容
    init(_ draft: SharedPresentation.campaigns.CampaignDraft) {
        self.init(
            name: draft.name,
            openDate: EpochMilliseconds(draft.openDateEpochMillis).date,
            closeDate: EpochMilliseconds(draft.closeDateEpochMillis).date,
            status: CampaignStatus(draft.status),
            notes: draft.notes,
            wantsReminder: draft.wantsReminder,
            reminderTimestamp: EpochMilliseconds(draft.reminderEpochMillis).date
        )
    }
}
