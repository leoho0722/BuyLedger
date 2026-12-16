//
//  OrderFeeEntryResolution.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 費用帶入的結果，包含帶入後的費用清單與付款方式是否保留
struct OrderFeeEntryResolution: Equatable, Sendable {

    // MARK: - Properties

    /// 帶入後的費用清單
    let entries: [OrderFeeEntry]

    /// 帶入後的付款方式名稱；被清空時為空字串
    let paymentMethod: String
}
