//
//  FeeItemWriteResult.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 費用項目寫入成功的結果，含同一筆交易結尾讀出的完整目錄與費用清單被改寫的訂單
struct FeeItemWriteResult: Equatable, Sendable {

    // MARK: - Properties

    /// 交易結尾讀出的完整目錄，呼叫端整份採用
    let catalog: LookupCatalog

    /// 費用清單被改名或合併改寫的訂單，不包含照片；新增與名稱不變的更新為空陣列
    let affectedOrders: [LedgerOrder]
}
