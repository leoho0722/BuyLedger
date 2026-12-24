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

    /// 驗證放回能用的共用資料庫後，使用者重試就寫回 SwiftData 並顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_放回共用資料庫後重試_寫回後顯示主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.saveOrder(.fixture(id: "A0002"))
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
