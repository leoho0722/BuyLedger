//
//  OrderStatus+SharedCoreModel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel

// MARK: - Init

extension OrderStatus {

    /// 由共用模組的訂單狀態建立
    ///
    /// 列出每個狀態、沒有 `default`，共用模組新增狀態時編譯失敗
    ///
    /// - Parameter status: 共用模組的訂單狀態
    init(_ status: SharedCoreModel.OrderStatus) {
        switch status {
        case .QUOTING:
            self = .quoting

        case .CONFIRMED:
            self = .confirmed

        case .PURCHASED:
            self = .purchased

        case .SHIPPING:
            self = .shipping

        case .PARTIALLY_ARRIVED:
            self = .partiallyArrived

        case .ARRIVED:
            self = .arrived

        case .DELIVERED:
            self = .delivered

        case .PICKED_UP:
            self = .pickedUp

        case .CANCELLED:
            self = .cancelled

        case .MERGED:
            self = .merged
        }
    }
}

// MARK: - Computed Properties

extension OrderStatus {

    /// 交給共用模組的訂單狀態
    var sharedOrderStatus: SharedCoreModel.OrderStatus {
        switch self {
        case .quoting:
            .QUOTING

        case .confirmed:
            .CONFIRMED

        case .purchased:
            .PURCHASED

        case .shipping:
            .SHIPPING

        case .partiallyArrived:
            .PARTIALLY_ARRIVED

        case .arrived:
            .ARRIVED

        case .delivered:
            .DELIVERED

        case .pickedUp:
            .PICKED_UP

        case .cancelled:
            .CANCELLED

        case .merged:
            .MERGED
        }
    }
}
