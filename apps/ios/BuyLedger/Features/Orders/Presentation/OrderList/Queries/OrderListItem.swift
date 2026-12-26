//
//  OrderListItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單清單的一列
struct OrderListItem: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 訂單編號
    let id: LedgerOrder.ID

    /// 訂單列顯示的值
    let content: OrderRowContent

    /// 長按選單是否列出合併
    let canMerge: Bool
}

// MARK: - Init

extension OrderListItem {

    /// 由共用模組的列建立，沒有商品時以替代文字顯示
    ///
    /// - Parameters:
    ///   - row: 共用模組的列
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(_ row: SharedPresentation.orderlist.OrderListRow, reader: SharedFieldReader) {
        self.init(
            id: row.id,
            content: OrderRowContent(
                customerName: row.customerName,
                date: EpochMilliseconds(row.orderedAtEpochMillis).date,
                itemSummary: row.itemSummary ?? LedgerOrder.emptyItemSummary,
                categories: row.categories,
                trailing: .statusAndProfit(
                    status: OrderStatus(row.status),
                    revenue: reader.decimal(row.revenue, field: "rows.revenue"),
                    profit: reader.decimal(row.profit, field: "rows.profit")
                )
            ),
            canMerge: row.canMerge
        )
    }
}

#if DEBUG

extension OrderListItem {

    /// 由範例訂單建立，供 Preview、畫面快照與測試使用
    ///
    /// - Parameter order: 範例訂單
    init(sample order: LedgerOrder) {
        self.init(
            id: order.id,
            content: OrderRowContent(order),
            canMerge: order.status != .merged && order.status != .cancelled
        )
    }
}

#endif
