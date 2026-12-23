//
//  ParityAcceptedPaymentMethod.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

/// 對照檔內訂單來源接受的付款方式
struct ParityAcceptedPaymentMethod: Codable, Sendable {

    // MARK: - Properties

    /// 付款方式名稱
    var paymentMethodName: String

    /// 搭配這個付款方式時的費用
    var fees: [ParityFeeValue] = []
}
