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

// MARK: - Init

extension ParityFeeValue {

    /// 由 App 的費用項目值轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter fee: 費用項目值
    init(_ fee: FeeItemValue) {
        self.init(feeItemName: fee.feeItemName, value: CanonicalDecimal(fee.value))
    }
}

// MARK: - Computed Properties

extension ParityFeeValue {

    /// App 使用的費用項目值
    var feeItemValue: FeeItemValue {
        FeeItemValue(feeItemName: feeItemName, value: value.value)
    }

    /// 資料庫內的費用
    var persisted: PersistedFeeItemValue {
        PersistedFeeItemValue(feeItemName: feeItemName, value: value.value)
    }
}
