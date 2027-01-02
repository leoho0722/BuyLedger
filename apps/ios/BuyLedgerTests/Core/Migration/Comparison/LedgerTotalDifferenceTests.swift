//
//  LedgerTotalDifferenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `LedgerTotalDifference` 的單元測試
struct LedgerTotalDifferenceTests {

    /// 驗證只列出不同的幣別與合計名稱，依幣別代碼排序
    @Test
    func findDifferences_各種合計不同_列出幣別與合計名稱() {
        // Given
        typealias Totals = LedgerTotalDifference.Totals
        let legacy = [
            "USD": Totals(orderCount: 2, chargedAmount: "300", itemCost: "120.5"),
            "TWD": Totals(orderCount: 1, chargedAmount: "10", itemCost: "5"),
            "JPY": Totals(orderCount: 3, chargedAmount: "900", itemCost: "450"),
            "EUR": Totals(orderCount: 1, chargedAmount: "7", itemCost: "3"),
        ]
        let shared = [
            "USD": Totals(orderCount: 2, chargedAmount: "301", itemCost: "120.5"),
            "TWD": Totals(orderCount: 1, chargedAmount: "10", itemCost: "5"),
            "JPY": Totals(orderCount: 4, chargedAmount: "900", itemCost: "451"),
        ]

        // When
        let differences = LedgerTotalComparison(legacy: legacy, shared: shared).findDifferences()

        // Then
        #expect(
            differences == [
                LedgerTotalDifference(
                    currency: "EUR",
                    totalNames: ["orderCount", "chargedAmount", "itemCost"]
                ),
                LedgerTotalDifference(currency: "JPY", totalNames: ["orderCount", "itemCost"]),
                LedgerTotalDifference(currency: "USD", totalNames: ["chargedAmount"]),
            ]
        )
    }
}
