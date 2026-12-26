//
//  FxRateRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 匯率列表的一列
struct FxRateRow: Equatable, Sendable {

    // MARK: - Properties

    /// 幣別代碼
    let currencyCode: String

    /// 1 單位換得的新台幣；沒有這個幣別的匯率或讀不懂時為 `nil`
    let rate: Decimal?
}

// MARK: - Identifiable

extension FxRateRow: Identifiable {

    /// 以幣別代碼為識別值，同一份清單內不重複
    var id: String {
        currencyCode
    }
}
