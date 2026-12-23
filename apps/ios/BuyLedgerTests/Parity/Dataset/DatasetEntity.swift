//
//  DatasetEntity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

/// 帳本的紀錄種類，依寫進資料集的順序排列
enum DatasetEntity: String, CaseIterable, Codable, Sendable {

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
