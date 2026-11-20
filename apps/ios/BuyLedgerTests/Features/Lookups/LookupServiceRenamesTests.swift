//
//  LookupServiceRenamesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `LookupService` 的單元測試，以記憶體資料庫檢查商品類別與對帳狀態改名時的主檔合併與訂單引用更新
struct LookupServiceRenamesTests {

    // spectra-scenario: lookup-management / A rename writes the stored lookup and the stored orders in one transaction
    // spectra-scenario: lookup-management / A rename writes the stored lookup and the stored orders in one transaction / a rename onto an existing name that succeeds
    /// 驗證多筆訂單引用舊類別時，主檔合併為新名稱，訂單類別陣列中的舊值 (含重複的) 全部改為新名稱，其他類別維持不變
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `.saveFailed(underlying:)` 或 `.fetchFailed(underlying:)`；
    ///   前置訂單資料不符或未讀回改名後的訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func renameItem_多筆訂單引用舊類別_合併主檔並更新所有引用() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let source = OrderServiceTestSupport.makeOrder(
            id: "ORDER-CATEGORY-SOURCE",
            categories: ["服飾", "配件", "服飾"]
        )
        let secondSource = OrderServiceTestSupport.makeOrder(
            id: "ORDER-CATEGORY-SECOND",
            categories: ["服飾"]
        )
        let target = OrderServiceTestSupport.makeOrder(
            id: "ORDER-CATEGORY-TARGET",
            categories: ["衣著"]
        )
        try await OrderServiceTestSupport.seed(
            [source, secondSource, target],
            categories: ["服飾", "衣著"],
            database: database
        )
        let orderService = OrderServiceTestSupport.makeService(database: database)
        let lookupService = LookupServiceTestSupport.makeService(database: database)
        let ordersBeforeRename = try await orderService.fetchOrders()
        try #require(
            ordersBeforeRename.first { $0.id == source.id }?.categories == ["服飾", "配件", "服飾"]
        )

        // When
        _ = try await lookupService.renameItem(
            .category,
            LookupItemRename(oldName: "服飾", newName: "衣著")
        )

        // Then
        let orders = try await orderService.fetchOrders()
        let categories = try await database.read { context throws(PersistenceError) in
            try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<CategoryRecord>()).map(\.name)
            }
        }
        let categoriesByID = Dictionary(uniqueKeysWithValues: orders.map { ($0.id, $0.categories) })
        #expect(categories.sorted() == ["衣著"])
        #expect(categoriesByID[source.id] == ["衣著", "配件", "衣著"])
        #expect(categoriesByID[secondSource.id] == ["衣著"])
        #expect(categoriesByID[target.id] == ["衣著"])
    }

    /// 驗證改名的目標類別原本不存在時，主檔的舊名稱換成新名稱，訂單的類別也改為新名稱
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `.saveFailed(underlying:)` 或 `.fetchFailed(underlying:)`；
    ///   未讀回改名後的訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func renameItem_目標類別不存在_新增主檔並更新訂單() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let order = OrderServiceTestSupport.makeOrder(
            id: "ORDER-CATEGORY-MISSING",
            categories: ["服飾"]
        )
        try await OrderServiceTestSupport.seed([order], categories: ["服飾"], database: database)
        let lookupService = LookupServiceTestSupport.makeService(database: database)

        // When
        _ = try await lookupService.renameItem(
            .category,
            LookupItemRename(oldName: "服飾", newName: "衣著")
        )

        // Then
        let categories = try await database.read { context throws(PersistenceError) in
            try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<CategoryRecord>()).map(\.name)
            }
        }
        #expect(categories.sorted() == ["衣著"])
        let stored = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: order.id, from: database)
        )
        #expect(stored.categories == ["衣著"])
    }

    /// 驗證對帳狀態改名為已存在的名稱時，主檔的舊項目併入目標名稱，訂單的對帳狀態也改為目標名稱
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `.saveFailed(underlying:)` 或 `.fetchFailed(underlying:)`；
    ///   未讀回改名後的訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func renameItem_對帳狀態改名成功_同步更新主檔與訂單() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let order = LedgerOrder.fixture(id: "ORDER-RECONCILIATION", reconciliationStatus: "待對帳")
        try await OrderServiceTestSupport.seed([order], database: database)
        try await database.write { context throws(PersistenceError) in
            context.insert(ReconciliationStatusRecord(name: "待對帳"))
            context.insert(ReconciliationStatusRecord(name: "orders.detail.label.confirmed"))
        }
        let lookupService = LookupServiceTestSupport.makeService(database: database)

        // When
        _ = try await lookupService.renameItem(
            .reconciliationStatus,
            LookupItemRename(oldName: "待對帳", newName: "orders.detail.label.confirmed")
        )

        // Then
        let names = try await database.read { context throws(PersistenceError) in
            try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<ReconciliationStatusRecord>()).map(\.name)
            }
        }
        #expect(names.sorted() == ["orders.detail.label.confirmed"])
        let stored = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: order.id, from: database)
        )
        #expect(stored.reconciliationStatus == "orders.detail.label.confirmed")
    }
}
