//
//  OrderStatusFilter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import Foundation

/// 訂單列表可使用的狀態篩選
enum OrderStatusFilter: Hashable, Sendable {

    /// 顯示全部訂單
    case all

    /// 顯示指定狀態的訂單
    ///
    /// - Parameter orderStatus: 要篩選的訂單狀態
    case status(OrderStatus)
}

// MARK: - Init

extension OrderStatusFilter {

    /// 由只列出的狀態建立
    ///
    /// - Parameter orderStatus: 只列出的訂單狀態；`nil` 代表全部
    init(_ orderStatus: OrderStatus?) {
        guard let orderStatus else {
            self = .all
            return
        }
        self = .status(orderStatus)
    }
}

// MARK: - Computed Properties

extension OrderStatusFilter {

    /// 篩選對應的訂單狀態
    var orderStatus: OrderStatus? {
        switch self {
        case .all:
            nil

        case .status(let status):
            status
        }
    }

    /// 顯示在篩選列中的標題
    var title: LocalizedStringResource {
        switch self {
        case .all:
            "common.action.label.all"

        case .status(let status):
            status.title
        }
    }
}

// MARK: - Identifiable

extension OrderStatusFilter: Identifiable {

    /// 篩選選項的穩定識別值
    var id: String {
        switch self {
        case .all:
            "all"

        case .status(let status):
            status.rawValue
        }
    }
}
