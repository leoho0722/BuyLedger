//
//  CampaignConfirmation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團操作執行前要使用者確認的事
struct CampaignConfirmation: Equatable, Sendable {

    // MARK: - Properties

    /// 要確認的操作
    let kind: Kind

    /// 開團名稱
    let campaignName: String
}

// MARK: - Init

extension CampaignConfirmation {

    /// 由共用模組的詳情確認建立
    ///
    /// - Parameter confirmation: 共用模組的詳情確認
    init(_ confirmation: SharedPresentation.campaigns.CampaignDetailConfirmation) {
        switch confirmation.kind {
        case .SETTLEMENT:
            self.init(kind: .settlement, campaignName: confirmation.campaignName)

        case .DELETION:
            self.init(kind: .detailDeletion, campaignName: confirmation.campaignName)
        }
    }
}

// MARK: - Nested Types

extension CampaignConfirmation {

    /// 要確認的操作種類
    enum Kind: Equatable, Sendable {

        /// 在清單刪除開團
        case listDeletion

        /// 在詳情刪除開團
        case detailDeletion

        /// 在詳情結團
        case settlement
    }
}

// MARK: - Computed Properties

extension CampaignConfirmation {

    /// 確認框標題
    var title: LocalizedStringResource {
        switch kind {
        case .detailDeletion, .listDeletion:
            "orders.general.label.deleteCampaign"

        case .settlement:
            "campaigns.detail.label.campaignSettlement"
        }
    }

    /// 確認框內文，帶入開團名稱
    var message: LocalizedStringResource {
        switch kind {
        case .detailDeletion, .listDeletion:
            LocalizedStringResource(
                "campaigns.detail.message.deleteCannotBeUndone",
                defaultValue: "\(campaignName)"
            )

        case .settlement:
            LocalizedStringResource(
                "campaigns.detail.message.settleCannotBeUndone",
                defaultValue: "\(campaignName)"
            )
        }
    }

    /// 執行操作的按鈕文字
    var confirmTitle: LocalizedStringResource {
        switch kind {
        case .detailDeletion, .listDeletion:
            "common.action.button.delete"

        case .settlement:
            "campaigns.list.label.settle"
        }
    }

    /// 確認後是否刪除資料，按鈕要標成破壞性操作
    var isDestructive: Bool {
        switch kind {
        case .detailDeletion, .listDeletion:
            true

        case .settlement:
            false
        }
    }
}
