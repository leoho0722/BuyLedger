//
//  PaymentMethodEditResult.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import Foundation

/// 付款方式編輯寫入成功的結果，含同一筆交易結尾讀出的完整目錄與被重算的訂單
struct PaymentMethodEditResult: Equatable, Sendable {

    // MARK: - Properties

    /// 交易結尾讀出的完整目錄，呼叫端整份採用
    let catalog: LookupCatalog

    /// 已改名並依共用規則正規化的受影響訂單，不包含照片
    let affectedOrders: [LedgerOrder]
}
