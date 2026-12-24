//
//  MonthlyFormulaProbe.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration
import Foundation

/// 以 App 與共用模組的公式各計算一次每個月份的合計並比較；App 的合計由擁有公式的 Feature 提供
struct MonthlyFormulaProbe: Sendable {

    // MARK: - Properties

    /// 以 App 的公式計算各月份的合計
    let evaluateMonths: EvaluateMonths
}

// MARK: - Nested Types

extension MonthlyFormulaProbe {

    /// 依序回傳每個基準日期所在月份的各項結果，以傳入的曆法劃分月份
    typealias EvaluateMonths = @Sendable (
        _ orders: [LedgerOrder],
        _ referenceDates: [Date],
        _ calendar: Calendar
    ) -> [[FormulaComparison.ResultItem]]
}

// MARK: - Internal Method

extension MonthlyFormulaProbe {

    /// 比較每一個有訂單的月份
    ///
    /// - Parameters:
    ///   - orders: 同一份快照的訂單
    ///   - calendar: 劃分月份的曆法與時區
    ///   - reconciliation: 共用模組的公式
    /// - Returns: 每一個不同的月份各一項，由舊到新；全部相同或沒有訂單時是空的
    /// - Note: 有一筆訂單無法轉換或計算時，每個月份都算不出來，只回傳一項
    func mismatches(
        in orders: [LegacyOrder],
        calendar: Calendar,
        reconciliation: KotlinReference<SharedMigration.FormulaReconciliation>
    ) -> [FormulaMismatch] {
        guard !orders.isEmpty else {
            return []
        }
        return autoreleasepool {
            compareMonths(of: orders, calendar: calendar, reconciliation: reconciliation)
        }
    }
}

// MARK: - Private Method

private extension MonthlyFormulaProbe {

    /// 計算並比較每一個有訂單的月份
    ///
    /// - Parameters:
    ///   - orders: 同一份快照的訂單，至少一筆
    ///   - calendar: 劃分月份的曆法與時區
    ///   - reconciliation: 共用模組的公式
    /// - Returns: 不同的月份，由舊到新
    func compareMonths(
        of orders: [LegacyOrder],
        calendar: Calendar,
        reconciliation: KotlinReference<SharedMigration.FormulaReconciliation>
    ) -> [FormulaMismatch] {
        let referenceDates = monthStarts(of: orders, calendar: calendar)
        do throws(SharedLedgerError) {
            let ledgerOrders = try orders.map { order throws(SharedLedgerError) in
                try FormulaComparison.OrderDecoder().decode(order)
            }
            let rawOrders = try orders.map { order throws(SharedLedgerError) in
                try LegacyRecordConverter().convert(order)
            }
            let evaluation = reconciliation.object.evaluateMonths(
                orders: rawOrders,
                referenceEpochMillis: referenceDates.map { EpochMilliseconds($0).value },
                timeZoneIdentifier: calendar.timeZone.identifier,
                firstWeekday: Int32(clamping: calendar.firstWeekday)
            )
            switch evaluation.sealedType() {
            case .evaluated(let result):
                let appMonths = evaluateMonths(ledgerOrders, referenceDates, calendar)
                let sharedMonths = result.value.months.map { month in
                    month.values.map { value in
                        FormulaComparison.ResultItem(value)
                    }
                }
                return referenceDates.enumerated().compactMap { index, referenceDate in
                    FormulaMismatch(
                        subject: .month(text: monthText(of: referenceDate, in: calendar.timeZone)),
                        appItems: items(at: index, in: appMonths),
                        sharedItems: items(at: index, in: sharedMonths)
                    )
                }

            case .failed(let result):
                return [FormulaMismatch(subject: .allMonths, sharedFailure: result.value.failure)]
            }
        } catch {
            return [FormulaMismatch(subject: .allMonths, conversionError: error)]
        }
    }

    /// 列出有訂單的月份
    ///
    /// - Parameters:
    ///   - orders: 訂單
    ///   - calendar: 劃分月份的曆法與時區
    /// - Returns: 每個月份的開始時間，不重複，由舊到新
    func monthStarts(of orders: [LegacyOrder], calendar: Calendar) -> [Date] {
        let starts = orders.map { order in
            calendar.dateInterval(of: .month, for: order.date)?.start ?? order.date
        }
        return Set(starts).sorted()
    }

    /// 取出一個月份的結果
    ///
    /// - Parameters:
    ///   - index: 月份的位置
    ///   - months: 各月份的結果
    /// - Returns: 該月份的結果；少算這個月份時是空的，每一項都會列為不同
    func items(
        at index: Int,
        in months: [[FormulaComparison.ResultItem]]
    ) -> [FormulaComparison.ResultItem] {
        months.indices.contains(index) ? months[index] : []
    }

    /// 寫出問題紀錄使用的月份
    ///
    /// - Parameters:
    ///   - date: 月份的開始時間
    ///   - timeZone: 劃分月份的時區
    /// - Returns: 西元年與月份，例如 `2026-12`，不受裝置語系與曆法影響
    func monthText(of date: Date, in timeZone: TimeZone) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month())
    }
}
