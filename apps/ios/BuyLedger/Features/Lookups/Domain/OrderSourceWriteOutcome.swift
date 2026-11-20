//
//  OrderSourceWriteOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源寫入的結果：成功時帶同一筆交易結尾讀出的完整目錄，被業務規則拒絕時帶原因
enum OrderSourceWriteOutcome: Equatable, Sendable {

    /// 寫入成功
    ///
    /// - Parameter catalog: 同一筆交易結尾讀出的完整目錄，呼叫端整份採用
    case written(LookupCatalog)

    /// 被業務規則拒絕，沒有寫入任何資料
    ///
    /// - Parameter rejection: 被拒絕的原因
    case rejected(OrderSourceRejection)
}
