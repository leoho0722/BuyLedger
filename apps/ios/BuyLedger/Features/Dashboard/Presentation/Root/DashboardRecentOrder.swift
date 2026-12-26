//
//  DashboardRecentOrder.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 總覽頁近期訂單的一列
struct DashboardRecentOrder: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 訂單編號
    let id: String

    /// 客戶姓名
    let customerName: String

    /// 顯示在頭像上的姓名縮寫
    let customerInitials: String

    /// 訂單狀態
    let status: OrderStatus

    /// 訂單日期
    let date: Date

    /// 商品摘要，每項商品一行；沒有商品時為 `nil`
    let itemSummary: String?

    /// 商品類別名稱，可能含有空白的名稱
    let categories: [String]

    /// 實際收款 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let revenue: Decimal?

    /// 獲利 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let profit: Decimal?
}

// MARK: - Init

extension DashboardRecentOrder {

    /// 由共用模組的近期訂單建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的近期訂單
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(_ item: SharedPresentation.dashboard.RecentOrderItem, reader: SharedFieldReader) {
        self.init(
            id: item.id,
            customerName: item.customerName,
            customerInitials: item.customerInitials,
            status: OrderStatus(item.status),
            date: EpochMilliseconds(item.orderedAtEpochMillis).date,
            itemSummary: item.itemSummary,
            categories: item.categories,
            revenue: reader.decimal(item.revenue, field: "recentOrders.revenue"),
            profit: reader.decimal(item.profit, field: "recentOrders.profit")
        )
    }
}

// MARK: - Computed Properties

extension DashboardRecentOrder {

    /// 訂單列顯示的值，和訂單頁使用同一種列；沒有商品時以替代文字顯示
    var rowContent: OrderRowContent {
        OrderRowContent(
            customerName: customerName,
            customerInitials: customerInitials,
            date: date,
            itemSummary: itemSummary ?? LedgerOrder.emptyItemSummary,
            categories: categories,
            trailing: .statusAndProfit(status: status, revenue: revenue, profit: profit)
        )
    }
}
