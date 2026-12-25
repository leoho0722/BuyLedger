//
//  OrdersConfirmation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 訂單分頁要使用者決定的事
enum OrdersConfirmation: Equatable, Sendable {

    /// 從清單刪除訂單
    ///
    /// - Parameter confirmation: 要刪除的訂單
    case listDeletion(OrderListDeleteConfirmation)

    /// 從詳情刪除訂單
    ///
    /// - Parameter message: 寫出客戶姓名的說明
    case detailDeletion(message: LocalizedStringResource)

    /// AI 摘要還沒啟用，可以前往設定
    case aiSummaryDisabled
}

// MARK: - Computed Properties

extension OrdersConfirmation {

    /// 確認框的標題
    var title: LocalizedStringResource {
        switch self {
        case .listDeletion(let confirmation):
            confirmation.title

        case .detailDeletion:
            "orders.detail.label.deleteOrder"

        case .aiSummaryDisabled:
            "orders.general.label.aiItemSummary"
        }
    }

    /// 確認框的內文
    var message: LocalizedStringResource {
        switch self {
        case .listDeletion(let confirmation):
            confirmation.message

        case .detailDeletion(let message):
            message

        case .aiSummaryDisabled:
            "orders.general.message.enableAiItem"
        }
    }
}
