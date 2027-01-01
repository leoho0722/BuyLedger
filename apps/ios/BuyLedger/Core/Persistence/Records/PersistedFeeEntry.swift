//
//  PersistedFeeEntry.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單上的一筆費用項目，持久層自有的形狀，欄位與編碼鍵改變屬於 schema 形狀變更
struct PersistedFeeEntry: Codable, Equatable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱
    let name: String

    /// 計算方式的原始字串
    let calculation: String

    /// 計算基準的原始字串
    let rateBase: String

    /// 尾數處理的原始字串
    let rounding: String

    /// 比例或固定金額的值
    let value: Decimal

    /// 費用來源的原始字串
    let origin: String
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension PersistedFeeEntry {

    /// 以領域層的費用快照建立，列舉改存原始字串
    ///
    /// - Parameter entry: 領域層的費用快照
    init(_ entry: OrderFeeEntry) {
        self.init(
            name: entry.name,
            calculation: entry.calculation.rawValue,
            rateBase: entry.rateBase.rawValue,
            rounding: entry.rounding.rawValue,
            value: entry.value,
            origin: entry.origin.rawValue
        )
    }
}
