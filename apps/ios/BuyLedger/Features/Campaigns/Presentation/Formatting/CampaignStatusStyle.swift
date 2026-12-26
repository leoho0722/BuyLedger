//
//  CampaignStatusStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import LeoKit

/// 開團狀態對應的視覺語意
enum CampaignStatusStyle {}

// MARK: - Internal Method

extension CampaignStatusStyle {

    /// 取得開團狀態對應的 `LKBadgeTone`
    ///
    /// - Parameter status: 開團狀態
    /// - Returns: 狀態標記使用的語意色調
    static func tone(for status: CampaignStatus) -> LKBadgeTone {
        switch status {
        case .ongoing:
            .brand

        case .closed:
            .neutral
        }
    }
}
