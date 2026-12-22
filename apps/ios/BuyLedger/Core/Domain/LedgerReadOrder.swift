//
//  LedgerReadOrder.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

/// 訂單與開團依日期排列的規則，與資料庫讀出的順序相同：日期由新到舊，日期相同時依編號
enum LedgerReadOrder {

}

// MARK: - Internal Method

extension LedgerReadOrder {

    /// 判斷訂單 `lhs` 是否應排在 `rhs` 之前
    ///
    /// - Parameters:
    ///   - lhs: 前面的訂單
    ///   - rhs: 後面的訂單
    /// - Returns: `lhs` 應排在 `rhs` 之前時為 `true`
    static func areInIncreasingOrder(_ lhs: LedgerOrder, _ rhs: LedgerOrder) -> Bool {
        guard lhs.date == rhs.date else {
            return lhs.date > rhs.date
        }
        return isIdentifier(lhs.id, orderedBefore: rhs.id)
    }

    /// 判斷開團 `lhs` 是否應排在 `rhs` 之前
    ///
    /// - Parameters:
    ///   - lhs: 前面的開團
    ///   - rhs: 後面的開團
    /// - Returns: `lhs` 應排在 `rhs` 之前時為 `true`
    static func areInIncreasingOrder(_ lhs: Campaign, _ rhs: Campaign) -> Bool {
        guard lhs.openDate == rhs.openDate else {
            return lhs.openDate > rhs.openDate
        }
        return isIdentifier(lhs.id, orderedBefore: rhs.id)
    }

    /// 以 UTF-8 位元組順序比較編號，不受語系影響，數字也不依數值比較
    ///
    /// - Parameters:
    ///   - lhs: 前面的編號
    ///   - rhs: 後面的編號
    /// - Returns: `lhs` 應排在 `rhs` 之前時為 `true`
    static func isIdentifier(_ lhs: String, orderedBefore rhs: String) -> Bool {
        lhs.utf8.lexicographicallyPrecedes(rhs.utf8)
    }
}
