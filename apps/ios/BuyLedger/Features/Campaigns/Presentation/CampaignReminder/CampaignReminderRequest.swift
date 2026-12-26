//
//  CampaignReminderRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import BuyLedgerSharedPresentation

/// 開團儲存或刪除之後的行事曆提醒要求，由表單與詳情送出、交給開團清單處理
enum CampaignReminderRequest: Equatable, Sendable {

    /// 開團已儲存，依表單的提醒設定建立、重建或移除行事曆事件
    ///
    /// - Parameters:
    ///   - campaignID: 開團識別值
    ///   - campaignName: 儲存後的名稱
    ///   - previousName: 儲存前的名稱；新增時為 `nil`
    ///   - wantsReminder: 是否要有提醒
    ///   - reminderEpochMillis: 提醒的時間 (Unix 毫秒)，原樣交回共用模組
    case saved(
        campaignID: Campaign.ID,
        campaignName: String,
        previousName: String?,
        wantsReminder: Bool,
        reminderEpochMillis: Int64
    )

    /// 開團已刪除，但行事曆事件沒有移除成功，要告知使用者
    ///
    /// - Parameter campaignID: 已刪除的開團識別值
    case removalFailed(campaignID: Campaign.ID)
}

// MARK: - Init

extension CampaignReminderRequest {

    /// 由共用模組的提醒要求建立
    ///
    /// - Parameter request: 共用模組的提醒要求
    init(_ request: any SharedPresentation.campaigns.CampaignReminderRequest) {
        switch request.sealedType() {
        case .saved(let saved):
            self = .saved(
                campaignID: saved.value.campaignId,
                campaignName: saved.value.campaignName,
                previousName: saved.value.previousName,
                wantsReminder: saved.value.wantsReminder,
                reminderEpochMillis: saved.value.reminderEpochMillis
            )

        case .removalFailed(let removalFailed):
            self = .removalFailed(campaignID: removalFailed.value.campaignId)
        }
    }
}

// MARK: - Computed Properties

extension CampaignReminderRequest {

    /// 交給開團清單的提醒要求
    var sharedReminderRequest: any SharedPresentation.campaigns.CampaignReminderRequest {
        switch self {
        case .saved(
            let campaignID,
            let campaignName,
            let previousName,
            let wantsReminder,
            let reminderEpochMillis
        ):
            SharedPresentation.campaigns.CampaignReminderRequest.Saved(
                campaignId: campaignID,
                campaignName: campaignName,
                previousName: previousName,
                wantsReminder: wantsReminder,
                reminderEpochMillis: reminderEpochMillis
            )

        case .removalFailed(let campaignID):
            SharedPresentation.campaigns.CampaignReminderRequest.RemovalFailed(
                campaignId: campaignID
            )
        }
    }
}
