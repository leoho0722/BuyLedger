//
//  SharedLedgerUnavailableTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// 記為主要來源的共用資料庫沒有資料、讀不到或恢復正常的單元測試，使用真正的兩個資料庫與狀態檔
struct SharedLedgerUnavailableTests {

    // spectra-scenario: primary-store-switch / An empty database recorded as primary
    /// 驗證共用資料庫是新建立的空資料庫時阻擋，不顯示空的帳本，SwiftData 的 300 筆訂單都保留
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫從來沒有填入資料_保留SwiftData的訂單() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: (1...300).map {
                MigrationTestDevice.makeOrderRecord(id: "A" + String($0 + 1_000))
            }
        )
        try await device.importLegacyStore()
        let operations = device.makeAssembly().makeOperations()
        _ = await operations.preparer.moveAside()
        let switchTime = EpochMilliseconds(MigrationTestDevice.launchTime)
        try operations.stateStore.recordSwitch(at: switchTime, legacyDataThrough: switchTime)
        try await operations.ledger.environment.object.close()

        // When
        let launch = await device.launchNextDay()

        // Then
        #expect(
            launch.status.gate == .blocked(
                LaunchBlock(
                    reason: .sharedUnavailable(.importNotCompleted),
                    legacyStore: .retired(dataThrough: switchTime, isStored: true),
                    sharedOrderCount: 0
                )
            )
        )
        #expect(try device.legacyPhotos().count == 300)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / An inferred primary store is confirmed later
    /// 驗證沒有切換過而狀態檔遺失、共用資料庫也打不開時先阻擋；之後讀得到它的紀錄就重新匯入並切換，
    /// 期間新增的訂單也在共用資料庫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_推斷之後讀得到共用資料庫_匯入SwiftData的訂單() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        // 內容要先全部寫回主檔，只留一個檔案才能換掉再放回去
        try device.executeOnSharedDatabase("PRAGMA journal_mode = DELETE")
        let sharedFileData = try Data(contentsOf: device.sharedDatabaseURL)
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        try device.damageSharedDatabase()
        let blockedLaunch = await device.launchNextDay()
        let inferredStore = device.state?.primaryStore
        try await blockedLaunch.terminate()
        try sharedFileData.write(to: device.sharedDatabaseURL)
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "B0001")])

        // When
        let launch = await device.launch(
            at: MigrationTestDevice.nextDayTime.addingTimeInterval(60)
        )

        // Then
        #expect(blockedLaunch.blockReason == .sharedUnavailable(.unreadable))
        #expect(inferredStore == .shared)
        let issues = try await launch.sharedStatus().issues
        #expect(launch.status.gate == .ready)
        #expect(issues.map(\.code).contains("migrationStateMissing"))
        #expect(device.state?.primaryStore == .shared)
        #expect(
            try await launch.orders.fetchOrders().map(\.id).sorted() == ["A0001", "B0001"]
        )
        #expect(try device.landingBackupNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證推斷不出主要來源而阻擋時，使用者確認移開之後匯入 SwiftData 並切換；從來沒有退役過，不必再選一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_推斷不出主要來源時移開_匯入SwiftData的訂單() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        try device.damageSharedDatabase()
        let checksum = try await device.legacyChecksum()
        let launch = await device.launchNextDay()
        let gate = launch.status.gate

        // When
        _ = await launch.perform(
            .resolveBlock(.moveSharedLedgerAside, reason: .sharedUnavailable(.unreadable))
        )

        // Then
        #expect(
            gate == .blocked(
                LaunchBlock(
                    reason: .sharedUnavailable(.unreadable),
                    legacyStore: .pending(orderCount: nil)
                )
            )
        )
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(try device.movedAsideDirectoryNames().count == 1)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證放回能用的共用資料庫後，使用者重試就顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_放回共用資料庫後重試_顯示主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger { orders in
            try await orders.putOrder(.fixture(id: "A0002"))
        }
        let directory = device.locations.sharedDatabaseDirectory
        let temporaryDirectory = device.locations.rootDirectory.appending(path: "Taken")
        try FileManager.default.moveItem(at: directory, to: temporaryDirectory)
        let launch = await device.launchNextDay()
        let reason = try #require(launch.blockReason)
        try FileManager.default.moveItem(at: temporaryDirectory, to: directory)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        #expect(reason == .sharedUnavailable(.fileMissing))
        #expect(launch.status.gate == .ready)
        #expect(
            try await launch.orders.fetchOrders().map(\.id).sorted() == ["A0001", "A0002"]
        )
        try await launch.terminate()
        try device.remove()
    }
}
