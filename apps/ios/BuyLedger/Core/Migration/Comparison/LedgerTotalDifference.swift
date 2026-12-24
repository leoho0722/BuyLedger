//
//  LedgerTotalDifference.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 一個幣別的合計在兩邊不同，只有合計的名稱，不含金額
struct LedgerTotalDifference: Equatable, Sendable {

    // MARK: - Properties

    /// 幣別代碼
    let currency: String

    /// 不同的合計名稱，會寫進問題紀錄
    let totalNames: [String]
}

// MARK: - Nested Types

extension LedgerTotalDifference {

    /// 一個幣別的合計，金額是兩邊共用的十進位寫法
    struct Totals: Equatable, Sendable {

        /// 訂單筆數
        let orderCount: Int

        /// 收款金額的合計
        let chargedAmount: String

        /// 商品成本的合計
        let itemCost: String
    }
}

// MARK: - Internal Method

extension LedgerTotalDifference {

    /// 找出兩邊不同的合計；只有一邊有的幣別，三個合計都算不同
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 依幣別代碼的合計
    ///   - shared: 共用資料庫依幣別代碼的合計
    /// - Returns: 依幣別代碼排序的差異，兩邊相同時是空的
    static func find(legacy: [String: Totals], shared: [String: Totals]) -> [Self] {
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
            return totalNames.isEmpty ? nil : Self(currency: currency, totalNames: totalNames)
        }
    }
}
