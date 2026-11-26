//
//  OrdersListQueryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrdersListQuery` 的單元測試，涵蓋主檔與訂單商品類別的合併去重
struct OrdersListQueryTests {

    /// 驗證合併主檔與訂單類別時，主檔類別原樣保留，訂單類別去除空白後略過空字串，重複類別只留一筆
    ///
    /// - Parameter testCase: 主檔類別、訂單類別與預期合併結果
    @Test(arguments: [
        MergedCategoriesCase(catalogCategories: [], orderCategories: [], expected: Set<String>([])),
        MergedCategoriesCase(
            catalogCategories: ["beauty"],
            orderCategories: ["beauty"],
            expected: Set<String>(["beauty"])
        ),
        MergedCategoriesCase(
            catalogCategories: [],
            orderCategories: [" beauty ", "\n snacks\t"],
            expected: Set<String>(["beauty", "snacks"])
        ),
        MergedCategoriesCase(
            catalogCategories: [],
            orderCategories: ["", "  "],
            expected: Set<String>([])
        ),
        MergedCategoriesCase(
            catalogCategories: ["3C"],
            orderCategories: ["books"],
            expected: Set<String>(["3C", "books"])
        ),
        MergedCategoriesCase(
            catalogCategories: [" spaced "],
            orderCategories: [],
            expected: Set<String>([" spaced "])
        ),
    ])
    func mergedCategories_主檔與訂單類別組合_依規則合併去重(testCase: MergedCategoriesCase) {
        // Given
        let orders = [
            LedgerOrder.fixture(id: "O1", categories: testCase.orderCategories),
        ]
        let catalog = LookupCatalog(categories: testCase.catalogCategories)

        // When
        let result = OrdersListQuery.mergedCategories(orders: orders, catalog: catalog)

        // Then
        #expect(result == testCase.expected)
    }
}

// MARK: - Nested Types

extension OrdersListQueryTests {

    /// 合併類別的主檔與訂單類別組合與預期結果的案例
    struct MergedCategoriesCase: Sendable {

        /// 主檔類別清單
        let catalogCategories: [String]

        /// 訂單商品類別清單
        let orderCategories: [String]

        /// 預期的合併類別集合
        let expected: Set<String>
    }
}
