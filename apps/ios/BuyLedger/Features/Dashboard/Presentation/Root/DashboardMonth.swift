//
//  DashboardMonth.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 總覽頁本月的金額與筆數，以及和上月的比較
///
/// 金額的單位是新台幣，比例 0.5 是 50%；共用模組交出的字串讀不懂時為 `nil`
struct DashboardMonth: Equatable, Sendable {

    // MARK: - Properties

    /// 營業額
    let revenue: Decimal?

    /// 成本
    let cost: Decimal?

    /// 淨獲利
    let profit: Decimal?

    /// 毛利率
    let margin: Decimal?

    /// 計入營收的訂單筆數
    let orderCount: Int

    /// 營業額相對上月的成長率，無法比較時為 `nil`
    let revenueChange: Decimal?

    /// 成本相對上月的成長率，無法比較時為 `nil`
    let costChange: Decimal?

    /// 淨獲利相對上月的成長率，無法比較時為 `nil`
    let profitChange: Decimal?

    /// 毛利率和上月的差，0.024 是 2.4 個百分點，無法比較時為 `nil`
    let marginChange: Decimal?
}

// MARK: - Init

extension DashboardMonth {

    /// 由共用模組的本月統計建立
    ///
    /// - Parameters:
    ///   - month: 共用模組的本月統計
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(_ month: SharedPresentation.dashboard.DashboardMonth, reader: SharedFieldReader) {
        self.init(
            revenue: reader.decimal(month.revenue, field: "revenue"),
            cost: reader.decimal(month.cost, field: "cost"),
            profit: reader.decimal(month.profit, field: "profit"),
            margin: reader.decimal(month.margin, field: "margin"),
            orderCount: Int(month.orderCount),
            revenueChange: reader.decimal(month.revenueChange, field: "revenueChange"),
            costChange: reader.decimal(month.costChange, field: "costChange"),
            profitChange: reader.decimal(month.profitChange, field: "profitChange"),
            marginChange: reader.decimal(month.marginChange, field: "marginChange")
        )
    }
}
