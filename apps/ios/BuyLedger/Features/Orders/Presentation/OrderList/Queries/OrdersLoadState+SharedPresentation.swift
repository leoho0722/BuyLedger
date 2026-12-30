//
//  OrdersLoadState+SharedPresentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

// MARK: - Init

extension OrdersLoadState {

    /// 由共用模組的讀取進度建立
    ///
    /// 列出每個進度、沒有 `default`，共用模組新增進度時編譯失敗
    ///
    /// - Parameter loadState: 共用模組的讀取進度
    init(_ loadState: SharedPresentation.orderlist.OrderListLoadState) {
        switch loadState {
        case .LOADING:
            self = .loading

        case .FAILED:
            self = .failed("orders.general.message.ordersLoadFailed")

        case .LOADED:
            self = .loaded
        }
    }
}
