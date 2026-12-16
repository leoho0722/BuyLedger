//
//  PersistedAcceptedPaymentMethod.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源接受的一種付款方式與該組合的費用，持久層自有的形狀，欄位與編碼鍵改變屬於 schema 形狀變更
struct PersistedAcceptedPaymentMethod: Codable, Equatable, Sendable {

    // MARK: - Properties

    /// 付款方式名稱
    let paymentMethodName: String

    /// 這個訂單來源搭配該付款方式時的費用項目值
    let fees: [PersistedFeeItemValue]
}
