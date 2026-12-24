//
//  OrdersPendingRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 訂單還有寫入沒有回應時先記下的請求，回應之後以最新的內容繼續
enum OrdersPendingRequest: Equatable, Sendable {

    /// 編輯指定訂單
    ///
    /// - Parameter id: 訂單識別值
    case edit(LedgerOrder.ID)

    /// 計算合併草稿
    ///
    /// - Parameters:
    ///   - primary: 候選清單上的主訂單
    ///   - secondary: 候選清單上的副訂單
    ///   - keptPhotos: 保留的照片資料
    case merge(primary: LedgerOrder, secondary: LedgerOrder, keptPhotos: [Data])
}

// MARK: - Computed Properties

extension OrdersPendingRequest {

    /// 繼續之前要等到沒有寫入的訂單
    var orderIDs: [LedgerOrder.ID] {
        switch self {
        case .edit(let id):
            return [id]

        case .merge(let primary, let secondary, _):
            return [primary.id, secondary.id]
        }
    }
}
