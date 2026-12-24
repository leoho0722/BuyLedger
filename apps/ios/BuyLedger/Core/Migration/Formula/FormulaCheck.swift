//
//  FormulaCheck.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation

/// 以同一份 SwiftData 快照對照兩邊的公式，並記下不同的項目與次數
struct FormulaCheck: Sendable {

    // MARK: - Properties

    /// 逐筆訂單的對照
    private let comparison: FormulaComparison

    /// 逐月合計的對照
    private let monthlyProbe: MonthlyFormulaProbe

    /// 劃分月份的曆法
    private let calendar: Calendar

    /// 記下結果的共用資料庫
    private let ledger: SharedLedger

    // MARK: - Init

    /// 建立對照的方式
    ///
    /// - Parameters:
    ///   - ledger: 記下結果的共用資料庫
    ///   - monthlyProbe: 逐月合計的對照
    ///   - deviceCalendar: 裝置的曆法；只用時區與每週的第一天，月份一律以西曆劃分，才會和共用模組相同
    init(ledger: SharedLedger, monthlyProbe: MonthlyFormulaProbe, deviceCalendar: Calendar) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = deviceCalendar.timeZone
        calendar.firstWeekday = deviceCalendar.firstWeekday
        self.calendar = calendar
        self.ledger = ledger
        self.monthlyProbe = monthlyProbe
        comparison = FormulaComparison(
            reconciliation: KotlinReference(ledger.environment.object.formulaReconciliation())
        )
    }
}

// MARK: - Internal Method

extension FormulaCheck {

    /// 對照每一筆訂單與每一個有訂單的月份，並記下結果；沒有訂單時沒有東西可以對照，不計次數
    ///
    /// - Parameter orders: 同一份快照的訂單
    func run(on orders: [LegacyOrder]) async {
        guard !orders.isEmpty else {
            return
        }

        let mismatches = comparison.mismatches(in: orders) + monthlyProbe.mismatches(
            in: orders,
            calendar: calendar,
            reconciliation: comparison.reconciliation
        )
        await ledger.recordFormulaCheck(mismatches)
    }
}
