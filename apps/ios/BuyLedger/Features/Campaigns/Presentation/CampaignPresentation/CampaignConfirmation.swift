//
//  CampaignConfirmation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團操作執行前要使用者確認的事
enum CampaignConfirmation: Equatable, Sendable {

    /// 在清單刪除開團
    ///
    /// - Parameter campaignName: 開團名稱
    case listDeletion(campaignName: String)

    /// 在詳情刪除開團
    ///
    /// - Parameter campaignName: 開團名稱
    case detailDeletion(campaignName: String)

    /// 在詳情結團
    ///
    /// - Parameter campaignName: 開團名稱
    case settlement(campaignName: String)
}

// MARK: - Init

extension CampaignConfirmation {

    /// 由共用模組的詳情確認建立
    ///
    /// - Parameter confirmation: 共用模組的詳情確認
    init(_ confirmation: SharedPresentation.campaigns.CampaignDetailConfirmation) {
        switch confirmation.kind {
        case .SETTLEMENT:
            self = .settlement(campaignName: confirmation.campaignName)

        case .DELETION:
            self = .detailDeletion(campaignName: confirmation.campaignName)
        }
    }
}

// MARK: - Computed Properties

extension CampaignConfirmation {

    /// 確認框標題
    var title: LocalizedStringResource {
        switch self {
        case .detailDeletion, .listDeletion:
            "orders.general.label.deleteCampaign"

        case .settlement:
            "campaigns.detail.label.campaignSettlement"
        }
    }

    /// 確認框內文，帶入開團名稱
    var message: LocalizedStringResource {
        switch self {
        case .detailDeletion(let campaignName), .listDeletion(let campaignName):
            LocalizedStringResource(
                "campaigns.detail.message.deleteUndoneNotice",
                defaultValue: "\(campaignName)"
            )

        case .settlement(let campaignName):
            LocalizedStringResource(
                "campaigns.detail.message.settleUndoneNotice",
                defaultValue: "\(campaignName)"
            )
        }
    }

    /// 執行操作的按鈕文字
    var confirmTitle: LocalizedStringResource {
        switch self {
        case .detailDeletion, .listDeletion:
            "common.action.button.delete"

        case .settlement:
            "campaigns.list.label.settle"
        }
    }

    /// 確認後是否刪除資料，按鈕要標成破壞性操作
    var isDestructive: Bool {
        switch self {
        case .detailDeletion, .listDeletion:
            true

        case .settlement:
            false
        }
    }
}
