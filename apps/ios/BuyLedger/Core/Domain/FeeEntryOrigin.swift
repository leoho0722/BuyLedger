//
//  FeeEntryOrigin.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 費用快照的來源
enum FeeEntryOrigin: String, CaseIterable, Codable, Sendable {

    /// 由訂單來源帶入
    case orderSource

    /// 由付款方式帶入
    case paymentMethod

    /// 其他來源，不屬於訂單來源或付款方式
    case other
}
