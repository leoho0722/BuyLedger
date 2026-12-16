//
//  FeeItemWriteOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 費用項目寫入的結果：成功時帶完整目錄與被改寫的訂單，被業務規則拒絕時帶原因
enum FeeItemWriteOutcome: Equatable, Sendable {

    /// 寫入成功
    ///
    /// - Parameter result: 同一筆交易結尾讀出的完整目錄與被改寫的訂單，呼叫端整份採用
    case written(FeeItemWriteResult)

    /// 被業務規則拒絕，沒有寫入任何資料
    ///
    /// - Parameter rejection: 被拒絕的原因
    case rejected(FeeItemRejection)
}
