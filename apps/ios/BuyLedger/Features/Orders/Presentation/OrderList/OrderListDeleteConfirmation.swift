//
//  OrderListDeleteConfirmation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單清單上等待使用者確認的刪除
struct OrderListDeleteConfirmation: Equatable, Sendable {

    // MARK: - Properties

    /// 要刪除的訂單編號
    let orderID: LedgerOrder.ID

    /// 客戶姓名，寫在確認訊息裡
    let customerName: String
}

// MARK: - Init

extension OrderListDeleteConfirmation {

    /// 由共用模組的刪除確認建立
    ///
    /// - Parameter confirmation: 共用模組的刪除確認
    init(_ confirmation: SharedPresentation.orderlist.OrderListDeleteConfirmation) {
        self.init(orderID: confirmation.orderId, customerName: confirmation.customerName)
    }
}

// MARK: - Computed Properties

extension OrderListDeleteConfirmation {

    /// 確認框的標題
    var title: LocalizedStringResource {
        "orders.detail.label.deleteOrder"
    }

    /// 確認框的內文，寫出客戶姓名
    var message: LocalizedStringResource {
        LocalizedStringResource(
            "orders.detail.message.deleteCannotBeUndone",
            defaultValue: "\(customerName)"
        )
    }
}
