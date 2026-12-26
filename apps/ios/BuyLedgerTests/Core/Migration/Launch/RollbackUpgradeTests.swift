//
//  RollbackUpgradeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 切換之後換回 2.7.0 再升級的單元測試，每次啟動都使用真正的兩個資料庫、照片檔與狀態檔
struct RollbackUpgradeTests {

    // MARK: - Properties

    /// 匯入時的照片
    private let importedPhoto = Data([1, 2, 3])

    /// 切換之後的照片
    private let newerPhoto = Data([4, 5, 6])

    // spectra-scenario: primary-store-switch / Rolling back after writing data
    // spectra-scenario: primary-store-switch / Upgrading again after a rollback
    /// 驗證切換後的寫入遺失一次寫回，換回 2.7.0 時補齊；在 2.7.0 的寫入遺失一次重做，再升級時也補齊
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func perform_切換後換回再升級_每次啟動的資料都完整() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [importedPhoto])]
        )
        let switched = await device.launchSharedBuild()
        let switchedOrders = switched.makeOrderService(for: device.makeDatabase())
        try await switchedOrders.saveOrderPersistingPhotos(
            .fixture(id: "A0002", photos: [importedPhoto])
        )
        // 停在快照時，之後的寫入都不會寫回
        _ = await switched.operations.coordinator.takeSnapshot {}
        try await switchedOrders.saveOrderPersistingPhotos(
            .fixture(id: "A0001", notes: "切換後修改", photos: [newerPhoto])
        )
        try await switchedOrders.createOrder(.fixture(id: "A0003"))
        try await switched.terminate()
        let schemaVersion = try sharedSchemaVersion(of: device)

        // When
        let rolledBack = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let landedOrders = try await rolledBack.makeOrderService(for: device.makeDatabase())
            .fetchOrders()
        let landedPhotos = try device.legacyPhotos()
        let landedChecksums = try await (device.legacyChecksum(), rolledBack.sharedChecksum())
        _ = await rolledBack.operations.coordinator.takeSnapshot {}
        try await rolledBack.makeOrderService(for: device.makeDatabase())
            .createOrder(.fixture(id: "B0001"))
        try await rolledBack.terminate()
        let upgraded = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(3_600)
        )

        // Then
        #expect(switched.status.mode == .sharedPrimary)
        #expect(rolledBack.preparedMode == .imported)
        #expect(Set(landedOrders.map(\.id)) == ["A0001", "A0002", "A0003"])
        #expect(landedOrders.first { $0.id == "A0001" }?.notes == "切換後修改")
        #expect(
            landedPhotos == ["A0001": [newerPhoto], "A0002": [importedPhoto], "A0003": []]
        )
        #expect(landedChecksums.0 == landedChecksums.1)
        #expect(try sharedSchemaVersion(of: device) == schemaVersion)
        let upgradedOrders = try await upgraded.makeOrderService(for: device.makeDatabase())
            .fetchOrders()
        #expect(upgraded.status.mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(Set(upgradedOrders.map(\.id)) == ["A0001", "A0002", "A0003", "B0001"])
        #expect(try await device.legacyChecksum() == upgraded.sharedChecksum())
        try await upgraded.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Rolling back after writing data
    /// 驗證換回 2.7.0 的途中終止就再升級，之後又換回時會自動寫回，而且另外寫一份冷備份
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func perform_換回途中終止後升級再換回_自動寫回並另寫備份() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [importedPhoto])]
        )
        try await device.terminateBeforeWriteBack { orders in
            try await orders.saveOrderPersistingPhotos(
                .fixture(id: "A0001", notes: "切換後修改", photos: [newerPhoto])
            )
        }
        try await LandingStop.partlyAligned.interruptLanding(on: device)
        let interruptedAttemptCount = try device.sharedMeta("landingAttemptCount")
        let upgraded = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )
        let alignedMode = await upgraded.perform(.compareStoresDaily)
        let alignedPhotos = try device.legacyPhotos()
        _ = await upgraded.operations.coordinator.takeSnapshot {}
        try await upgraded.makeOrderService(for: device.makeDatabase())
            .createOrder(.fixture(id: "A0002"))
        try await upgraded.terminate()

        // When
        let rolledBack = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(3_600))
        )

        // Then
        #expect(interruptedAttemptCount == "1")
        #expect(alignedMode == .sharedPrimary)
        #expect(alignedPhotos == ["A0001": [newerPhoto]])
        #expect(rolledBack.status.gate == .ready)
        #expect(rolledBack.preparedMode == .imported)
        #expect(device.state?.primaryStore == .swiftData)
        #expect(try device.legacyPhotos() == ["A0001": [newerPhoto], "A0002": []])
        #expect(try await device.legacyChecksum() == rolledBack.sharedChecksum())
        #expect(try device.sharedMeta("landingAttemptCount") == nil)
        // 對齊與換回的備份合計只留最新兩份，途中終止的那一份已經移除；凍結的 2.7.0 不認得對齊的備份，會多留一份
        #expect(try device.alignmentBackupNames() == ["alignment-20261225T093115123Z"])
        #expect(try device.landingBackupNames() == ["landing-20261225T103015123Z"])
        try await rolledBack.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension RollbackUpgradeTests {

    /// 讀出共用資料庫檔案記錄的 schema 版本
    ///
    /// - Parameter device: 共用資料庫所在的裝置
    /// - Returns: schema 版本
    /// - Throws: 開啟資料庫或讀取失敗時丟出錯誤
    func sharedSchemaVersion(of device: MigrationTestDevice) throws -> [String] {
        try SQLiteTestDatabase.firstColumnValues(
            of: "PRAGMA user_version",
            at: device.sharedDatabaseURL
        )
    }
}
