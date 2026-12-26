//
//  FeeRounding+SharedCoreModel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel

// MARK: - Init

extension FeeRounding {

    /// 由共用模組的尾數處理方式建立
    ///
    /// - Parameter rounding: 共用模組的尾數處理方式
    init(_ rounding: SharedCoreModel.FeeRounding) {
        switch rounding {
        case .UNROUNDED:
            self = .unrounded

        case .ROUND_UP:
            self = .roundUp

        case .ROUND_HALF_UP:
            self = .roundHalfUp

        case .ROUND_DOWN:
            self = .roundDown
        }
    }
}

// MARK: - Computed Properties

extension FeeRounding {

    /// 交給共用模組的尾數處理方式
    var sharedFeeRounding: SharedCoreModel.FeeRounding {
        switch self {
        case .unrounded:
            .UNROUNDED

        case .roundUp:
            .ROUND_UP

        case .roundHalfUp:
            .ROUND_HALF_UP

        case .roundDown:
            .ROUND_DOWN
        }
    }
}
