//
//  LedgerComparisonPhotoTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LedgerComparison` 在快照之後才讀照片時的單元測試，使用真正的兩個資料庫
struct LedgerComparisonPhotoTests {

    // spectra-scenario: shadow-dual-write / A photo changes during the comparison
    /// 驗證取快照之後才換照片、改客戶與新增訂單時，先重做再重讀照片，不算不符
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func compare_比對期間換照片與新增訂單_結果相同() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [OrderRecord(order: makeOrder(photos: [Data([1])]))]
        )
        let launch = await device.launchAfterImport()
        let coordinator = launch.operations.coordinator
        let comparison = launch.operations.comparison
        let orders = OrderMirror(
            database: device.makeDatabase(),
            mirroring: launch.mirroring,
            makeUUID: { UUID() }
        )
        let baseline = try await comparison.takeSnapshot()

        // When
        try await orders.service.saveOrderPersistingPhotos(
            makeOrder(customerName: "Bob", photos: [Data([2])])
        )
        try await orders.service.saveOrder(.fixture(id: "A0002"))
        let result = try await comparison.compare(baseline)
        await coordinator.resume(settlingThrough: baseline.baseline)

        // Then
        #expect(result == LedgerComparisonResult(outcome: .matched, issues: []))
        await coordinator.waitUntilIdle()
        #expect(coordinator.suspicion == nil)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證重讀之後照片仍然不同時記下訂單編號與欄位名稱
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func compare_共用資料庫的照片不同_記下訂單編號() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [OrderRecord(order: makeOrder(photos: [Data([1])]))]
        )
        let launch = await device.launchAfterImport()
        let sharedOrders = SharedOrderAdapter(
            environment: launch.operations.ledger.environment,
            makeUUID: { UUID() }
        ).service
        try await sharedOrders.saveOrderPersistingPhotos(makeOrder(photos: [Data([3])]))
        let comparison = launch.operations.comparison

        // When
        let result = try await comparison.compare(comparison.takeSnapshot())

        // Then
        let expectedIssue = MigrationIssue(
            .shadowRecordMismatch,
            entity: .order,
            reference: "A0001",
            detail: "photos"
        )
        #expect(result == LedgerComparisonResult(outcome: .mismatched, issues: [expectedIssue]))
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension LedgerComparisonPhotoTests {

    /// 建立不引用任何主檔的訂單
    ///
    /// - Parameters:
    ///   - customerName: 客戶姓名
    ///   - photos: 照片
    /// - Returns: 編號固定的訂單
    func makeOrder(customerName: String = "Amy", photos: [Data]) -> LedgerOrder {
        .fixture(
            id: "A0001",
            customer: LedgerCustomer(name: customerName, initials: "AM", tier: .regular),
            orderSource: "",
            paymentMethod: "",
            photos: photos
        )
    }
}
