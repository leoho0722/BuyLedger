//
//  LKBadgeTone+OrderStatus.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit

// MARK: - Init

extension LKBadgeTone {

    /// 依訂單狀態決定狀態標記的語意色調
    ///
    /// - Parameter status: 訂單狀態
    init(_ status: OrderStatus) {
        switch status {
        case .quoting, .confirmed, .purchased, .shipping, .arrived:
            self = .brand

        case .partiallyArrived:
            self = .warning

        case .delivered, .pickedUp:
            self = .success

        case .cancelled:
            self = .danger

        case .merged:
            self = .neutral
        }
    }
}
