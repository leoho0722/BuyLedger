//
//  ParityOrderSource.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 對照檔內的訂單來源
struct ParityOrderSource: Codable, Sendable {

    // MARK: - Properties

    /// 訂單來源名稱
    var name: String

    /// 訂單來源的費用
    var fees: [ParityFeeValue] = []

    /// 接受的付款方式
    var acceptedPaymentMethods: [ParityAcceptedPaymentMethod] = []
}

// MARK: - Computed Properties

extension ParityOrderSource {

    /// 資料庫內的紀錄
    var record: OrderSourceRecord {
        let record = OrderSourceRecord(name: name)
        record.fees = fees.map(\.persisted)
        record.acceptedPaymentMethods = acceptedPaymentMethods.map {
            PersistedAcceptedPaymentMethod(
                paymentMethodName: $0.paymentMethodName,
                fees: $0.fees.map(\.persisted)
            )
        }
        return record
    }
}
