//
//  LedgerContentPair.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData

/// 兩個資料庫在同一個時點的帳本，以及各自算好的逐筆雜湊與金額合計
struct LedgerContentPair: Sendable {

    // MARK: - Properties

    /// SwiftData 的帳本，訂單要帶著照片的雜湊
    let legacy: LegacyLedgerSnapshot

    /// SwiftData 的逐筆雜湊與金額合計
    let legacyReport: LedgerDatasetReport

    /// 共用資料庫的帳本
    let shared: KotlinReference<SharedData.LedgerSnapshot>

    /// 共用資料庫的逐筆雜湊與金額合計
    let sharedReport: KotlinReference<SharedData.RawDatasetReport>
}

// MARK: - Internal Method

extension LedgerContentPair {

    /// 找出兩邊的差異
    ///
    /// - Returns: 兩邊的差異，相同時是空的
    /// - Throws: 找不出不同的欄位時丟出 `SharedLedgerError`
    func findDifferences() throws(SharedLedgerError) -> [LedgerDifference] {
        try LedgerRecordComparison(
            legacy: LedgerDifference.Side(legacy: legacy, records: legacyReport.records),
            shared: LedgerDifference.Side(shared: shared, records: sharedReport.object.records)
        )
        .findDifferences()
    }

    /// 找出兩邊依幣別不同的金額合計
    ///
    /// - Returns: 依幣別代碼排序的差異，兩邊相同時是空的
    func findTotalDifferences() -> [LedgerTotalDifference] {
        typealias Totals = LedgerTotalDifference.Totals
        let legacyTotals = legacyReport.controlTotals.map { total in
            (
                total.currency,
                Totals(
                    orderCount: total.orderCount,
                    chargedAmount: total.chargedAmount.text,
                    itemCost: total.itemCost.text
                )
            )
        }
        let sharedTotals = sharedReport.object.controlTotals.map { total in
            (
                total.currency,
                Totals(
                    orderCount: Int(total.orderCount),
                    chargedAmount: total.chargedAmount,
                    itemCost: total.itemCost
                )
            )
        }
        return LedgerTotalComparison(
            // Swift 把不同的 Unicode 寫法視為同一個鍵，幣別代碼不是標準寫法時可能重複
            legacy: Dictionary(legacyTotals) { first, _ in first },
            shared: Dictionary(sharedTotals) { first, _ in first }
        )
        .findDifferences()
    }
}
