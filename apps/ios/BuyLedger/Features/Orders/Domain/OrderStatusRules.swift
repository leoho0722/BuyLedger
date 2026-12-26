//
//  OrderStatusRules.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/7.
//

/// 訂單畫面共用的狀態選項與合併資格規則
enum OrderStatusRules {

}

// MARK: - Internal Method

extension OrderStatusRules {

    /// 保留原有狀態順序，僅已合併訂單可選取已合併
    ///
    /// - Parameter status: 訂單目前狀態
    /// - Returns: 此訂單的可選狀態
    static func selectableStatuses(for status: OrderStatus) -> [OrderStatus] {
        OrderStatus.allCases.filter { $0 != .merged || status == .merged }
    }

    /// 判斷訂單是否可進入合併流程
    ///
    /// - Parameter status: 訂單目前狀態
    /// - Returns: 未合併且未取消時為可合併
    static func canMerge(status: OrderStatus) -> Bool {
        status != .merged && status != .cancelled
    }

    /// 判斷訂單是否可以併入主訂單
    ///
    /// - Parameters:
    ///   - candidate: 要併入的訂單
    ///   - primary: 主訂單
    /// - Returns: 不是同一筆、可進入合併流程，而且幣別與客戶都和主訂單相同時為 `true`
    static func canMerge(_ candidate: LedgerOrder, into primary: LedgerOrder) -> Bool {
        candidate.id != primary.id
            && canMerge(status: candidate.status)
            && candidate.currency == primary.currency
            && candidate.customer.name == primary.customer.name
    }
}
