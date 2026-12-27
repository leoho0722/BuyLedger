//
//  LedgerComparisonTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `LedgerComparison` 的單元測試，使用真正的兩個資料庫
struct LedgerComparisonTests {

    /// 驗證共用資料庫的照片不同時記下訂單編號與欄位名稱
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func compare_共用資料庫的照片不同_記下訂單編號() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [Data([1])])]
        )
        try await device.importLegacyStore()
        let operations = device.makeAssembly().makeOperations()
        operations.launch.legacyStore.open()
        try #require(await operations.ledger.open().status != nil)
        let orders = SharedOrderTestAccess(
            environment: operations.ledger.environment,
            makeUUID: { UUID() }
        )
        let order = try #require(try await orders.fetchOrders().first)
        try await orders.putOrder(order.rebuilt(photos: [Data([3])]))
        let comparison = operations.launch.switching.comparison

        // When
        let result = try await comparison.compare(comparison.takeSnapshot())

        // Then
        let expectedIssue = MigrationIssue(
            .shadowRecordMismatch,
            entity: .order,
            reference: "A0001",
            detail: "photos"
        )
        #expect(result.outcome == .mismatched)
        #expect(result.issues == [expectedIssue])
        try await operations.ledger.environment.object.close()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / SwiftData is empty and the shared database is not
    /// 驗證 SwiftData 沒有訂單而共用資料庫有時，不算資料不同，記下兩邊的筆數
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func compare_SwiftData沒有訂單而共用資料庫有_不算資料不同() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(), CategoryRecord(name: "Snacks")]
        )
        try await device.importLegacyStore()
        try device.removeLegacyRecords(of: OrderRecord.self)
        let operations = device.makeAssembly().makeOperations()
        operations.launch.legacyStore.open()
        try #require(await operations.ledger.open().status != nil)
        let comparison = operations.launch.switching.comparison

        // When
        let result = try await comparison.compare(comparison.takeSnapshot())

        // Then
        let expectedIssue = MigrationIssue(
            .legacyStoreEmpty,
            entity: .order,
            detail: "source=0 shared=1"
        )
        #expect(result.outcome == .legacyStoreEmpty)
        #expect(result.issues == [expectedIssue])
        try await operations.ledger.environment.object.close()
        try device.remove()
    }
}
