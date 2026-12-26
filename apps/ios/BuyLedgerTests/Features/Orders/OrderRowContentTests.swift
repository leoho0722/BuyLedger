//
//  OrderRowContentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Dependencies
import Foundation
import Testing

@testable import BuyLedger

/// `OrderRowContent` 的單元測試，涵蓋由訂單建立的兩種訂單列
struct OrderRowContentTests {

    // MARK: - Properties

    /// 收款 1,000 元、成本 650 元，有兩項商品與兩個類別的訂單
    private let order = LedgerOrder.fixture(
        id: "A1",
        customer: LedgerCustomer(name: "林小明", initials: "LM", tier: .vip),
        status: .shipping,
        date: TestEnvironment.fixedNow,
        items: [
            LedgerOrderItem(id: UUID(0), name: "香水", quantity: 1, unitPrice: 400),
            LedgerOrderItem(id: UUID(1), name: "針織外套", quantity: 2, unitPrice: 100),
        ],
        itemCost: 600,
        domesticShipping: 50,
        chargedAmount: 1_000,
        categories: ["美妝", "服飾"]
    )

    /// 驗證訂單列的客戶、日期、每行一項的商品摘要與類別取自訂單，右欄是狀態、實際收款與獲利
    @Test("訂單列的右欄顯示狀態、實際收款與獲利")
    func init_訂單_帶入欄位與財務摘要() {
        // Given

        // When
        let content = OrderRowContent(order)

        // Then
        #expect(
            content == OrderRowContent(
                customerName: "林小明",
                customerInitials: "LM",
                date: TestEnvironment.fixedNow,
                itemSummary: "香水 x1\n針織外套 x2",
                categories: ["美妝", "服飾"],
                trailing: .statusAndProfit(status: .shipping, revenue: 1_000, profit: 350)
            )
        )
    }

    /// 驗證合併候選列只有右欄和訂單列不同，顯示客戶實付金額
    @Test("合併候選列的右欄顯示客戶實付金額")
    func init_合併候選訂單_右欄是客戶實付金額() {
        // Given

        // When
        let content = OrderRowContent(mergeCandidate: order)

        // Then
        #expect(
            content == OrderRowContent(
                customerName: "林小明",
                customerInitials: "LM",
                date: TestEnvironment.fixedNow,
                itemSummary: "香水 x1\n針織外套 x2",
                categories: ["美妝", "服飾"],
                trailing: .chargedAmount(1_000)
            )
        )
    }
}
