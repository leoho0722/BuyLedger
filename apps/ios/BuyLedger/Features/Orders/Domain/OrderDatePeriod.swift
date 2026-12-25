//
//  OrderDatePeriod.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import Foundation

/// 訂單列表使用的日期區間篩選
enum OrderDatePeriod: Hashable, CaseIterable, Sendable {

    /// 顯示全部日期
    case all

    /// 僅顯示本週的訂單
    case thisWeek

    /// 僅顯示本月的訂單
    case thisMonth

    /// 僅顯示上個月的訂單
    case lastMonth

    // MARK: - Properties

    /// 訂單瀏覽列表中提供的固定順序
    static let orderBrowsingCases: [OrderDatePeriod] = [
        .all,
        .thisWeek,
        .thisMonth,
        .lastMonth,
    ]
}

// MARK: - Computed Properties

extension OrderDatePeriod {

    /// 顯示在篩選列中的標題
    var title: LocalizedStringResource {
        switch self {
        case .all:
            "orders.general.label.allTime"

        case .thisWeek:
            "orders.list.label.week"

        case .thisMonth:
            "orders.list.label.month"

        case .lastMonth:
            "orders.general.label.lastMonth"
        }
    }
}

// MARK: - Identifiable

extension OrderDatePeriod: Identifiable {

    /// 篩選選項的穩定識別值
    var id: String {
        rawIdentifier
    }
}

// MARK: - Private Method

private extension OrderDatePeriod {

    /// 篩選選項在 UI 與測試中使用的字串識別值
    var rawIdentifier: String {
        switch self {
        case .all:
            "all"

        case .thisWeek:
            "thisWeek"

        case .thisMonth:
            "thisMonth"

        case .lastMonth:
            "lastMonth"
        }
    }
}
