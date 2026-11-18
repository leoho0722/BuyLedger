//
//  LedgerOrder+OrderMutation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/8/2.
//

import Foundation

// MARK: - Computed Properties

extension LedgerOrder {

    /// 供訂單列表搜尋使用的正規化文字
    var searchableText: String {
        ([
            id,
            customer.name,
            customer.initials,
            orderSource,
            currency.rawValue,
        ] + categories + items.map(\.name))
        .joined(separator: " ")
        .lowercased()
    }
}

// MARK: - Internal Method

extension LedgerOrder {

    /// 回傳只改變訂單狀態的複本
    ///
    /// - Parameter newStatus: 新的訂單狀態
    /// - Returns: 重建後的訂單
    func withStatus(_ newStatus: OrderStatus) -> LedgerOrder {
        rebuilt(status: newStatus)
    }

    /// 回傳只改變收款狀態的複本
    ///
    /// - Parameter newReceiptStatus: 新的收款狀態
    /// - Returns: 重建後的訂單
    func withPaymentReceiptStatus(_ newReceiptStatus: PaymentReceiptStatus) -> LedgerOrder {
        rebuilt(paymentReceiptStatus: newReceiptStatus)
    }
}
