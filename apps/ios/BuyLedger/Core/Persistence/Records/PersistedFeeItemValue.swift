//
//  PersistedFeeItemValue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單來源或付款方式設定中，某個費用項目的值，持久層自有的形狀，欄位與編碼鍵改變屬於 schema 形狀變更
struct PersistedFeeItemValue: Codable, Equatable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱
    let feeItemName: String

    /// 比例或固定金額的值
    let value: Decimal
}
