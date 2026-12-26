//
//  CampaignStatus+SharedCoreModel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel

// MARK: - Init

extension CampaignStatus {

    /// 由共用模組的開團狀態建立
    ///
    /// 列出每個狀態、沒有 `default`，共用模組新增狀態時編譯失敗
    ///
    /// - Parameter status: 共用模組的開團狀態
    init(_ status: SharedCoreModel.CampaignStatus) {
        switch status {
        case .ONGOING:
            self = .ongoing

        case .CLOSED:
            self = .closed
        }
    }
}

// MARK: - Computed Properties

extension CampaignStatus {

    /// 交給共用模組的開團狀態
    var sharedCampaignStatus: SharedCoreModel.CampaignStatus {
        switch self {
        case .ongoing:
            .ONGOING

        case .closed:
            .CLOSED
        }
    }
}
