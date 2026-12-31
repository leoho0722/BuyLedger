//
//  LedgerTotalComparison.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/31.
//

/// 依幣別比對 SwiftData 與共用資料庫的合計
struct LedgerTotalComparison {

    // MARK: - Properties

    /// SwiftData 依幣別代碼的合計
    let legacy: [String: LedgerTotalDifference.Totals]

    /// 共用資料庫依幣別代碼的合計
    let shared: [String: LedgerTotalDifference.Totals]
}

// MARK: - Internal Method

extension LedgerTotalComparison {

    /// 找出兩邊不同的合計；只有一邊有的幣別，三個合計都算不同
    ///
    /// - Returns: 依幣別代碼排序的差異，兩邊相同時是空的
    func findDifferences() -> [LedgerTotalDifference] {
        Set(legacy.keys).union(shared.keys).sorted().compactMap { currency in
            let (legacyTotals, sharedTotals) = (legacy[currency], shared[currency])
            var totalNames: [String] = []
            if legacyTotals?.orderCount != sharedTotals?.orderCount {
                totalNames.append("orderCount")
            }
            if legacyTotals?.chargedAmount != sharedTotals?.chargedAmount {
                totalNames.append("chargedAmount")
            }
            if legacyTotals?.itemCost != sharedTotals?.itemCost {
                totalNames.append("itemCost")
            }
            return totalNames.isEmpty
                ? nil
                : LedgerTotalDifference(currency: currency, totalNames: totalNames)
        }
    }
}
