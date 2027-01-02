//
//  PaymentReceiptStatus+SharedPaymentReceiptStatus.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel

// MARK: - Computed Properties

extension PaymentReceiptStatus {

    /// 交給共用模組的收款狀態
    var sharedPaymentReceiptStatus: SharedCoreModel.PaymentReceiptStatus {
        switch self {
        case .pending:
            .PENDING

        case .received:
            .RECEIVED
        }
    }
}
