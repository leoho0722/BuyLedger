//
//  ParityFeeValue.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 對照檔內的一個費用項目值
struct ParityFeeValue: Codable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱
    var feeItemName: String

    /// 比例或固定金額的值
    var value: CanonicalDecimal
}

// MARK: - Computed Properties

extension ParityFeeValue {

    /// 資料庫內的費用
    var persisted: PersistedFeeItemValue {
        PersistedFeeItemValue(feeItemName: feeItemName, value: value.value)
    }
}
