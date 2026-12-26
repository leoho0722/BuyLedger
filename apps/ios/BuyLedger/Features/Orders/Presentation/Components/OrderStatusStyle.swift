//
//  OrderStatusStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit

/// 訂單狀態對應的視覺語意
enum OrderStatusStyle {}

// MARK: - Internal Method

extension OrderStatusStyle {

    /// 取得訂單狀態對應的 `LKBadgeTone`
    ///
    /// - Parameter status: 訂單狀態
    /// - Returns: 狀態標記使用的語意色調
    static func tone(for status: OrderStatus) -> LKBadgeTone {
        switch status {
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
