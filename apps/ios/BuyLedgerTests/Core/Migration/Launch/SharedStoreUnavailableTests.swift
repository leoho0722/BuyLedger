//
//  SharedStoreUnavailableTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 共用資料庫是主要來源卻不能使用的單元測試，使用真正的兩個資料庫與狀態檔
struct SharedStoreUnavailableTests {

    // spectra-scenario: shadow-dual-write / The shared database file is missing
    /// 驗證每一種不能使用的情況都只顯示阻擋畫面：不匯入、不建立檔案，狀態檔與 SwiftData 都不變
    ///
    /// - Parameter damage: 不能使用的原因
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: SharedStoreDamage.allCases)
    func perform_共用資料庫不能使用_只顯示阻擋畫面(damage: SharedStoreDamage) async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: ["A0001", "A0002"].map { MigrationTestDevice.makeOrderRecord(id: $0) }
        )
        try await device.switchToSharedStore()
        try damage.apply(to: device)
        let checksum = try await device.legacyChecksum()
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(launch.gates.count == 2)
        #expect(launch.blockReason == .sharedUnavailable(damage.cause))
        #expect(launch.blockReason?.resolutions == [.retry, .continueWithLegacyStore])
        #expect(mode == .needsAttention(.sharedStoreIsPrimary))
        #expect(device.summaries.count == 1)
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The shared database was never filled
    /// 驗證共用資料庫是新建立的空資料庫時，SwiftData 的 300 筆訂單都保留，阻擋畫面有兩邊的筆數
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
        let firstLaunch = await device.launch(device.makeAssembly())
        _ = await firstLaunch.operations.preparer.moveAside()
        try firstLaunch.operations.stateStore.recordSwitch(
            at: EpochMilliseconds(MigrationTestDevice.launchTime)
        )
        try await firstLaunch.terminate()

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        #expect(
            launch.status.gate == .blocked(
                LaunchBlock(
                    reason: .sharedUnavailable(.importNotCompleted),
                    legacyOrderCount: 300,
                    sharedOrderCount: 0
                )
            )
        )
        #expect(try device.legacyPhotos().count == 300)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / An inferred primary store is confirmed later
    // spectra-scenario: primary-store-switch / An inferred primary store is confirmed later
    /// 驗證沒有切換過而狀態檔遺失、共用資料庫也打不開時先阻擋；之後讀得到它的紀錄就改回以 SwiftData 為主，
    /// 期間新增的訂單不會被清掉
    ///
    /// - Parameter buildPrimaryStore: 再次啟動的版本以哪一個資料庫為主
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [MigrationPrimaryStore.swiftData, .shared])
    func perform_推斷之後讀得到共用資料庫_保留SwiftData的訂單(
        buildPrimaryStore: MigrationPrimaryStore
    ) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        // 內容要先全部寫回主檔，只留一個檔案才能換掉再放回去
        try device.executeOnSharedDatabase("PRAGMA journal_mode = DELETE")
        let sharedFileData = try Data(contentsOf: device.sharedDatabaseURL)
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        try device.damageSharedDatabase()
        let blockedLaunch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                buildPrimaryStore: buildPrimaryStore
            )
        )
        let inferredStore = device.state?.primaryStore
        try await blockedLaunch.terminate()
        try sharedFileData.write(to: device.sharedDatabaseURL)
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "B0001")])

        // When
        let launch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime.addingTimeInterval(60),
                buildPrimaryStore: buildPrimaryStore
            )
        )

        // Then
        #expect(blockedLaunch.blockReason == .sharedUnavailable(.unreadable))
        #expect(inferredStore == .shared)
        let issues = try await launch.sharedStatus().issues
        #expect(launch.status.gate == .ready)
        #expect(issues.map(\.code).contains("migrationStateMissing"))
        #expect(device.state?.primaryStore == buildPrimaryStore)
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "B0001"])
        #expect(try device.landingBackupNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證放回能用的共用資料庫後，使用者重試就寫回 SwiftData 並顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_放回共用資料庫後重試_寫回後顯示主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        let directory = device.locations.sharedDatabaseDirectory
        let temporaryDirectory = device.locations.rootDirectory.appending(path: "Taken")
        try FileManager.default.moveItem(at: directory, to: temporaryDirectory)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let reason = try #require(launch.blockReason)
        try FileManager.default.moveItem(at: temporaryDirectory, to: directory)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        #expect(reason == .sharedUnavailable(.fileMissing))
        #expect(launch.status.gate == .ready)
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "A0002"])
        try await launch.terminate()
        try device.remove()
    }
}
