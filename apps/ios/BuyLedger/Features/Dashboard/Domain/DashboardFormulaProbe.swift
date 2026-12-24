//
//  DashboardFormulaProbe.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 以總覽頁的統計提供各月份的合計，讓資料遷移和共用模組的公式比較
struct DashboardFormulaProbe: Sendable {

    // MARK: - Properties

    /// 月度淨獲利目標；不影響比較的四項結果，共用模組固定以 0 計算
    let monthlyGoal: Decimal
}

// MARK: - Computed Properties

extension DashboardFormulaProbe {

    /// 交給資料遷移的逐月比較
    var probe: MonthlyFormulaProbe {
        MonthlyFormulaProbe { orders, referenceDates, calendar in
            referenceDates.map { referenceDate in
                items(orders: orders, referenceDate: referenceDate, calendar: calendar)
            }
        }
    }
}

// MARK: - Private Method

private extension DashboardFormulaProbe {

    /// 計算一個月份的營業額、成本、獲利與毛利率
    ///
    /// - Parameters:
    ///   - orders: 全部訂單
    ///   - referenceDate: 月份的基準日期
    ///   - calendar: 劃分月份的曆法
    /// - Returns: 四項結果，名稱與順序和共用模組相同
    func items(
        orders: [LedgerOrder],
        referenceDate: Date,
        calendar: Calendar
    ) -> [FormulaComparison.ResultItem] {
        let stats = DashboardStats(
            orders: orders,
            monthlyGoal: monthlyGoal,
            referenceDate: referenceDate,
            calendar: calendar
        )
        return [
            FormulaComparison.ResultItem(name: "revenue", amount: stats.revenue),
            FormulaComparison.ResultItem(name: "cost", amount: stats.cost),
            FormulaComparison.ResultItem(name: "profit", amount: stats.profit),
            FormulaComparison.ResultItem(name: "margin", amount: stats.margin),
        ]
    }
}
