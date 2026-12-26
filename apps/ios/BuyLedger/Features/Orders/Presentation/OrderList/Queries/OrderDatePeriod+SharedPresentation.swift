//
//  OrderDatePeriod+SharedPresentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

// MARK: - Init

extension OrderDatePeriod {

    /// 由共用模組的日期區間建立
    ///
    /// 列出每個區間、沒有 `default`，共用模組新增區間時編譯失敗
    ///
    /// - Parameter period: 共用模組的日期區間
    init(_ period: SharedPresentation.orderlist.OrderListDatePeriod) {
        switch period {
        case .ALL:
            self = .all

        case .THIS_WEEK:
            self = .thisWeek

        case .THIS_MONTH:
            self = .thisMonth

        case .LAST_MONTH:
            self = .lastMonth
        }
    }
}

// MARK: - Computed Properties

extension OrderDatePeriod {

    /// 交給共用模組的日期區間
    var sharedDatePeriod: SharedPresentation.orderlist.OrderListDatePeriod {
        switch self {
        case .all:
            .ALL

        case .thisWeek:
            .THIS_WEEK

        case .thisMonth:
            .THIS_MONTH

        case .lastMonth:
            .LAST_MONTH
        }
    }
}
