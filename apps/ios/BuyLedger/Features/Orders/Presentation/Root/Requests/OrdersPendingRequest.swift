//
//  OrdersPendingRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 訂單還有寫入沒有回應時先記下的請求，回應之後以最新的內容開啟
enum OrdersPendingRequest: Equatable, Sendable {

    /// 編輯指定訂單
    ///
    /// - Parameter id: 訂單識別值
    case edit(LedgerOrder.ID)

    /// 選擇要與指定訂單合併的副訂單
    ///
    /// - Parameter id: 主訂單識別值
    case merge(LedgerOrder.ID)
}
