//
//  OrderStatus+BadgeTone.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit

// MARK: - Computed Properties

extension OrderStatus {

    /// 狀態標記使用的語意色調
    var badgeTone: LKBadgeTone {
        switch self {
        case .quoting, .confirmed, .purchased, .shipping, .arrived:
            .brand

        case .partiallyArrived:
            .warning

        case .delivered, .pickedUp:
            .success

        case .cancelled:
            .danger

        case .merged:
            .neutral
        }
    }
}
