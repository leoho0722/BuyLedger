//
//  AcceptedPaymentMethod.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源可接受的一種付款方式，以及該付款方式對應的費用數值
struct AcceptedPaymentMethod: Equatable, Sendable {

    // MARK: - Properties

    /// 付款方式名稱
    let paymentMethodName: String

    /// 此付款方式套用的費用數值
    let fees: [FeeItemValue]
}
