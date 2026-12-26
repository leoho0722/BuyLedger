//
//  FeeCalculation+SharedCoreModel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel

// MARK: - Init

extension FeeCalculation {

    /// 由共用模組的計算方式建立
    ///
    /// - Parameter calculation: 共用模組的計算方式
    init(_ calculation: SharedCoreModel.FeeCalculation) {
        switch calculation {
        case .FIXED_AMOUNT:
            self = .fixedAmount

        case .RATE:
            self = .rate
        }
    }
}

// MARK: - Computed Properties

extension FeeCalculation {

    /// 交給共用模組的計算方式
    var sharedFeeCalculation: SharedCoreModel.FeeCalculation {
        switch self {
        case .fixedAmount:
            .FIXED_AMOUNT

        case .rate:
            .RATE
        }
    }
}
