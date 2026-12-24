//
//  SharedPrimaryWriteBackTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// 以共用資料庫為主時，正式組裝的 Service 把寫入寫回 SwiftData 的單元測試，使用真正的兩個資料庫與狀態檔
struct SharedPrimaryWriteBackTests {

    // MARK: - Properties

    /// 新訂單的兩張照片
    private let photos = [Data([1, 2, 3]), Data([4, 5, 6])]

    // spectra-scenario: primary-store-switch / Creating an order with photos after the switch
    // spectra-scenario: primary-store-switch / Changing the status of an order with photos
    // spectra-scenario: primary-store-switch / Inserting an order through a save operation
    /// 驗證新增、儲存與改狀態都寫回 SwiftData，照片相同而且改狀態不影響照片
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func makeRuntime_切換後寫入訂單_照片與內容都寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [])
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        let orders = OrderMirror(
            database: device.makeDatabase(),
            mirroring: runtime.mirroring,
            makeUUID: { UUID() }
        )
        .service

        // When
        try await orders.createOrder(.fixture(id: "A0001", photos: photos))
        try await orders.saveOrderPersistingPhotos(.fixture(id: "A0002", photos: [photos[0]]))
        try await orders.saveOrder(.fixture(id: "A0001", status: .delivered))
        await runtime.service.waitUntilIdle()

        // Then
        let report = try #require(await runtime.service.refreshedStatus().report)
        let legacyOrders = try await OrderService.swiftData(database: device.makeDatabase())
            .fetchOrders()
        #expect(try device.legacyPhotos() == ["A0001": photos, "A0002": [photos[0]]])
        #expect(legacyOrders.first { $0.id == "A0001" }?.status == .delivered)
        #expect(report.ledger.status?.recordCounts == report.legacyRecordCounts)
        #expect(report.ledger.status?.shadow.mismatchCount == 0)
        #expect(runtime.mirroring.coordinator.permission == .shadow)
        #expect(device.alignmentSummaries == [])
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A mismatch after the switch
    /// 驗證寫回失敗時不用另外要求就比對並對齊，之後兩邊相同而且共用資料庫不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func makeRuntime_寫回失敗_自動對齊() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(id: "A0001")]
        )
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        let orders = OrderMirror(
            database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 1),
            mirroring: runtime.mirroring,
            makeUUID: { UUID() }
        )
        .service

        // When
        try await orders.createOrder(.fixture(id: "B0001", photos: photos))
        await runtime.service.waitUntilIdle()

        // Then
        #expect(try device.legacyPhotos() == ["A0001": [], "B0001": photos])
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(runtime.mirroring.coordinator.permission == .shadow)
        #expect(runtime.mirroring.coordinator.suspicion == nil)
        try await assembly.environment.close()
        try device.remove()
    }
}
