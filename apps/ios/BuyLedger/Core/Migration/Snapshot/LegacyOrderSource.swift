//
//  LegacyOrderSource.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 讀出的一筆訂單來源
struct LegacyOrderSource: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單來源名稱
    var name: String

    /// 此訂單來源的費用項目值
    var fees: [PersistedFeeItemValue]

    /// 接受的付款方式與各自的費用
    var acceptedPaymentMethods: [PersistedAcceptedPaymentMethod]
}

// MARK: - Init

extension LegacyOrderSource {

    /// 由紀錄轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter record: 訂單來源紀錄
    init(_ record: OrderSourceRecord) {
        name = record.name
        fees = record.fees
        acceptedPaymentMethods = record.acceptedPaymentMethods
    }
}
