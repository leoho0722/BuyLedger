//
//  FeeItemValue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 費用項目與其數值的配對
struct FeeItemValue: Equatable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱
    let feeItemName: String

    /// 數值；比例存小數，固定金額存 TWD
    let value: Decimal
}
