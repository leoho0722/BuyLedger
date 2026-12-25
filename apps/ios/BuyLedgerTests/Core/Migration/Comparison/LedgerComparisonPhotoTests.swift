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

    /// 驗證共用資料庫的照片不同時記下訂單編號與欄位名稱
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func compare_共用資料庫的照片不同_記下訂單編號() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [OrderRecord(order: makeOrder(photos: [Data([1])]))]
        )
        let launch = await device.launchAfterImport()
        let sharedOrders = SharedOrderTestAccess(
            environment: launch.operations.ledger.environment,
            makeUUID: { UUID() }
        ).service
        try await sharedOrders.upsertOrderPersistingPhotos(makeOrder(photos: [Data([3])]))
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
        #expect(result.outcome == .mismatched)
        #expect(result.issues == [expectedIssue])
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
