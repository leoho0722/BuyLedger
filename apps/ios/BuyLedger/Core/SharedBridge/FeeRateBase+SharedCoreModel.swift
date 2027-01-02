//
//  FeeRateBase+SharedCoreModel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel

// MARK: - Init

extension FeeRateBase {

    /// 由共用模組的比例基準建立
    ///
    /// - Parameter rateBase: 共用模組的比例基準
    init(_ rateBase: SharedCoreModel.FeeRateBase) {
        switch rateBase {
        case .FOREIGN_CARD_PAYMENT:
            self = .foreignCardPayment

        case .CHARGED_AMOUNT:
            self = .chargedAmount
        }
    }
}

// MARK: - Computed Properties

extension FeeRateBase {

    /// 交給共用模組的比例基準
    var sharedFeeRateBase: SharedCoreModel.FeeRateBase {
        switch self {
        case .foreignCardPayment:
            .FOREIGN_CARD_PAYMENT

        case .chargedAmount:
            .CHARGED_AMOUNT
        }
    }
}
