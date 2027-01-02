//
//  OrderRowContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 訂單列顯示的值，訂單頁、合併畫面與總覽頁都由共用模組的資料建立
struct OrderRowContent: Equatable, Sendable {

    // MARK: - Properties

    /// 客戶姓名
    let customerName: String

    /// 訂單日期
    let date: Date

    /// 商品摘要，每項商品一行；沒有商品時為 `nil`，由畫面顯示說明
    let itemSummary: String?

    /// 商品類別名稱，可能含有空白的名稱
    let categories: [String]

    /// 右欄顯示的內容
    let trailing: Trailing
}

// MARK: - Init

#if DEBUG

extension OrderRowContent {

    /// 由範例訂單建立，右欄是狀態、實際收款與損益，供 Preview、畫面快照與測試使用
    ///
    /// - Parameter order: 範例訂單
    init(_ order: LedgerOrder) {
        let summary = order.summary
        self.init(
            order: order,
            trailing: .statusAndProfit(
                status: order.status,
                revenue: summary.revenue,
                profit: summary.profit
            )
        )
    }

    /// 由範例訂單建立合併候選列，右欄是客戶實付金額
    ///
    /// - Parameter order: 範例訂單
    init(mergeCandidate order: LedgerOrder) {
        self.init(order: order, trailing: .chargedAmount(order.chargedAmount))
    }

    /// 由範例訂單與指定的右欄內容建立
    ///
    /// - Parameters:
    ///   - order: 範例訂單
    ///   - trailing: 右欄顯示的內容
    private init(order: LedgerOrder, trailing: Trailing) {
        self.init(
            customerName: order.customer.name,
            date: order.date,
            itemSummary: order.itemSummary,
            categories: order.categories,
            trailing: trailing
        )
    }
}

#endif

// MARK: - Nested Types

extension OrderRowContent {

    /// 右欄顯示的內容，金額的單位是新台幣
    enum Trailing: Equatable, Sendable {

        /// 狀態膠囊、實際收款與損益 (訂單列表與總覽頁)
        ///
        /// - Parameters:
        ///   - status: 訂單狀態
        ///   - revenue: 實際收款，來源讀不懂時為 `nil`
        ///   - profit: 獲利，來源讀不懂時為 `nil`
        case statusAndProfit(status: OrderStatus, revenue: Decimal?, profit: Decimal?)

        /// 客戶實付金額與「客戶實付」標籤 (合併候選列)
        ///
        /// - Parameter amount: 客戶實付金額，來源讀不懂時為 `nil`
        case chargedAmount(Decimal?)
    }
}
