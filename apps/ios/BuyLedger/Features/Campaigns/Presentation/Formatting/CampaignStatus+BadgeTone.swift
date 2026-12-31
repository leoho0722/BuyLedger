//
//  CampaignStatus+BadgeTone.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import LeoKit

// MARK: - Computed Properties

extension CampaignStatus {

    /// 狀態標記使用的語意色調
    var badgeTone: LKBadgeTone {
        switch self {
        case .ongoing:
            .brand

        case .closed:
            .neutral
        }
    }
}
