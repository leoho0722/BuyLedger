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
