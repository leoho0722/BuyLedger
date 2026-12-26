//
//  DashboardRecentOrderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `DashboardRecentOrder` 的單元測試，涵蓋交給訂單列的值
struct DashboardRecentOrderTests {

    /// 驗證近期訂單的客戶、日期、摘要、類別、狀態與金額都交給訂單列
    @Test("近期訂單的每個欄位都交給訂單列")
    func rowContent_有商品的訂單_欄位逐一帶入() {
        // Given
        let order = makeOrder(itemSummary: "香水 x1\n針織外套 x2")

        // When
        let content = order.rowContent

        // Then
        #expect(
            content == OrderRowContent(
                customerName: "林小明",
                customerInitials: "LM",
                date: TestEnvironment.fixedNow,
                itemSummary: "香水 x1\n針織外套 x2",
                categories: ["美妝"],
                trailing: .statusAndProfit(status: .shipping, revenue: 1_000, profit: nil)
            )
        )
    }

    /// 驗證沒有商品的近期訂單顯示和訂單頁相同的替代文字
    @Test("沒有商品的近期訂單顯示替代文字")
    func rowContent_沒有商品_顯示和訂單頁相同的替代文字() {
        // Given
        let order = makeOrder(itemSummary: nil)

        // When
        let summary = order.rowContent.itemSummary

        // Then
        #expect(summary == "未命名商品")
        #expect(summary == OrderRowContent(LedgerOrder.fixture(id: "A1", items: [])).itemSummary)
    }
}

// MARK: - Private Method

private extension DashboardRecentOrderTests {

    /// 建立只區分商品摘要的近期訂單，獲利讀不懂
    ///
    /// - Parameter itemSummary: 商品摘要，沒有商品時為 `nil`
    /// - Returns: 近期訂單
    func makeOrder(itemSummary: String?) -> DashboardRecentOrder {
        DashboardRecentOrder(
            id: "A1",
            customerName: "林小明",
            customerInitials: "LM",
            status: .shipping,
            date: TestEnvironment.fixedNow,
            itemSummary: itemSummary,
            categories: ["美妝"],
            revenue: 1_000,
            profit: nil
        )
    }
}
