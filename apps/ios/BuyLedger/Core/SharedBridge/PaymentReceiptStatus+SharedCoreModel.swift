//
//  PaymentReceiptStatus+SharedCoreModel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel

// MARK: - Init

extension PaymentReceiptStatus {

    /// 由共用模組的收款狀態建立
    ///
    /// 列出每個狀態、沒有 `default`，共用模組新增狀態時編譯失敗
    ///
    /// - Parameter status: 共用模組的收款狀態
    init(_ status: SharedCoreModel.PaymentReceiptStatus) {
        switch status {
        case .PENDING:
            self = .pending

        case .RECEIVED:
            self = .received
        }
    }
}
