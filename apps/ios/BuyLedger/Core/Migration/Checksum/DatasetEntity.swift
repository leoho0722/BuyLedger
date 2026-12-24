//
//  DatasetEntity.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 帳本的紀錄種類，依寫進資料集的順序排列
enum DatasetEntity: String, CaseIterable, Sendable {

    /// 商品類別
    case category

    /// 付款方式
    case paymentMethod

    /// 訂單來源
    case orderSource

    /// 對帳狀態
    case reconciliationStatus

    /// 費用項目
    case feeItem

    /// 開團
    case campaign

    /// 開團的行事曆提醒
    case campaignReminderLink

    /// 訂單
    case order
}

// MARK: - Computed Properties

extension DatasetEntity {

    /// 紀錄的鍵是否為識別碼；其他種類的鍵是使用者輸入的名稱，不可以寫進問題紀錄
    var hasIdentifier: Bool {
        switch self {
        case .campaign, .campaignReminderLink, .order:
            true

        case .category, .paymentMethod, .orderSource, .reconciliationStatus, .feeItem:
            false
        }
    }

    /// 狀態頁顯示的紀錄種類名稱
    var title: LocalizedStringResource {
        switch self {
        case .category:
            "orders.list.label.itemCategory"

        case .paymentMethod:
            "orders.list.label.paymentMethod"

        case .orderSource:
            "orders.detail.label.orderSource"

        case .reconciliationStatus:
            "orders.edit.label.reconciliationStatus"

        case .feeItem:
            "orders.lookup.label.feeItem"

        case .campaign:
            "orders.detail.title.campaigns"

        case .campaignReminderLink:
            "campaigns.detail.label.orderReminder"

        case .order:
            "orders.list.title"
        }
    }
}
