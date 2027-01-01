//
//  LKBadgeTone+CampaignStatus.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import LeoKit

// MARK: - Init

extension LKBadgeTone {

    /// 依開團狀態決定狀態標記的語意色調
    ///
    /// - Parameter status: 開團狀態
    init(_ status: CampaignStatus) {
        switch status {
        case .ongoing:
            self = .brand

        case .closed:
            self = .neutral
        }
    }
}
