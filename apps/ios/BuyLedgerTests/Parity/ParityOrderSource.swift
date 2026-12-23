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

// MARK: - Init

extension ParityOrderSource {

    /// 由 App 的訂單來源轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter info: 訂單來源
    init(_ info: OrderSourceInfo) {
        self.init(
            name: info.name,
            fees: info.fees.map { ParityFeeValue($0) },
            acceptedPaymentMethods: info.acceptedPaymentMethods.map {
                ParityAcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: $0.fees.map {
                        ParityFeeValue($0)
                    }
                )
            }
        )
    }
}

// MARK: - Computed Properties

extension ParityOrderSource {

    /// App 使用的訂單來源
    var orderSourceInfo: OrderSourceInfo {
        OrderSourceInfo(
            name: name,
            fees: fees.map(\.feeItemValue),
            acceptedPaymentMethods: acceptedPaymentMethods.map {
                AcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: $0.fees.map(\.feeItemValue)
                )
            }
        )
    }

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
