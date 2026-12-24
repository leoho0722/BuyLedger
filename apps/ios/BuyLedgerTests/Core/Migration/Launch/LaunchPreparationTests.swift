//
//  LaunchPreparationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// 主內容出現之前的準備：開啟資料庫時連續終止，以及較新的狀態檔
struct LaunchPreparationTests {

    // spectra-scenario: shadow-dual-write / Opening the shared database keeps terminating the app
    /// 驗證 SwiftData 為主而連續三次在開啟時終止後，接下來兩次啟動都不碰共用資料庫就顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData為主而連續終止三次_之後兩次啟動都不開啟資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.damageSharedDatabase()
        try recordUnfinishedLaunches(3, on: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)

        for _ in 1...2 {
            // When
            let launch = await device.launch(device.makeAssembly())
            let mode = await launch.perform(.importLegacyStore)

            // Then
            #expect(launch.gates == [.checking, .ready])
            #expect(launch.preparedMode == .needsAttention(.repeatedInterruptions))
            #expect(mode == .needsAttention(.repeatedInterruptions))
            #expect(try unfinishedLaunchCount(on: device) == 3)
            #expect(try Data(contentsOf: device.sharedDatabaseURL) == databaseData)
            #expect(try device.movedAsideDirectoryNames() == [])
            #expect(launch.operations.stateStore.sequences?.keepsLedgerOnRebuild == false)
            try await launch.terminate()
        }
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Opening the shared database keeps terminating the app
    /// 驗證共用資料庫為主而連續終止三次時顯示阻擋畫面，使用者重試就重新計次並寫回
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫為主而連續終止三次_重試後寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        try recordUnfinishedLaunches(3, on: device)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let block = launch.status.gate
        let reason = LaunchBlockReason.sharedUnavailable(.repeatedInterruptions)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        #expect(block == .blocked(LaunchBlock(reason: reason, legacyOrderCount: 1)))
        #expect(launch.status.gate == .ready)
        #expect(try unfinishedLaunchCount(on: device) == 0)
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "A0002"])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Opening the shared database keeps terminating the app
    /// 驗證連續終止後選擇以現有的資料繼續時，這次不碰共用資料庫，下次啟動才移開
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續終止後以現有的資料繼續_下次啟動才移開() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        try recordUnfinishedLaunches(3, on: device)
        let firstLaunch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        _ = await firstLaunch.perform(
            .resolveBlock(
                .continueWithLegacyStore,
                reason: .sharedUnavailable(.repeatedInterruptions)
            )
        )
        let gate = firstLaunch.status.gate
        let importedMode = await firstLaunch.perform(.importLegacyStore)
        let namesInFirstLaunch = try device.movedAsideDirectoryNames()
        try await firstLaunch.terminate()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(60))
        )

        // Then
        #expect(gate == .ready)
        #expect(importedMode == .needsAttention(.moveAsideUnfinished))
        #expect(namesInFirstLaunch == [])
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .notImported)
        #expect(
            try device.movedAsideDirectoryNames()
                == ["BuyLedger-shared-retired-20261225T093015123Z"]
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The migration state file cannot be read
    /// 驗證狀態檔恢復可以讀取之後，使用者重試就顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔恢復可以讀取_重試後顯示主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let stateFileURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        try MigrationStateStoreTestSupport.setPermissions(0o000, at: stateFileURL)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let reason = launch.blockReason
        try MigrationStateStoreTestSupport.setPermissions(0o644, at: stateFileURL)

        // When
        let mode = await launch.perform(.resolveBlock(.retry, reason: .stateFileUnavailable))

        // Then
        #expect(reason == .stateFileUnavailable)
        #expect(launch.status.gate == .ready)
        #expect(mode == .imported)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證開啟之後的檢查途中，序號檔已經計入這次啟動；得出結果才歸零
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_檢查途中_這次啟動已經計入次數() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.removeOrder("A0001")
        }
        let sequenceFileURL = MigrationStateStoreTestSupport.sequenceFileURL(
            in: device.locations.rootDirectory
        )
        let countDuringCheck = LockIsolated<Int?>(nil)
        let database = LegacyDatabaseSpy(
            device.makeDatabase(),
            afterRead: {
                let object = try? MigrationStateStoreTestSupport.readObject(at: sequenceFileURL)
                let count = object?["unfinishedLaunchCount"] as? Int
                countDuringCheck.setValue(count)
            }
        )

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime, database: database)
        )

        // Then
        #expect(launch.blockReason == .sharedUnavailable(.ordersMissing))
        #expect(countDuringCheck.value == 1)
        #expect(try unfinishedLaunchCount(on: device) == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔由較新的版本寫入時，從第一個畫面就阻擋，而且不寫入任何檔案
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔由較新的版本寫入_阻擋且不寫檔() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let root = device.locations.rootDirectory
        let stateFileData = Data(#"{"schemaVersion": 2, "primaryStore": "remote"}"#.utf8)
        try stateFileData.write(to: MigrationStateStoreTestSupport.stateFileURL(in: root))
        let sequenceFileURL = MigrationStateStoreTestSupport.sequenceFileURL(in: root)
        let sequenceFileData = try Data(contentsOf: sequenceFileURL)
        let filePaths = try device.filePaths()
        let assembly = device.makeAssembly()

        // When
        let launch = await device.launch(assembly)
        let mode = await launch.perform(.importLegacyStore)

        // Then
        let initialGate = assembly.makeOperations().launch.initialGate
        #expect(initialGate == .blocked(LaunchBlock(reason: .newerState)))
        #expect(launch.blockReason == .newerState)
        #expect(mode == .needsAttention(.newerStateFile))
        #expect(device.stateFileData == stateFileData)
        #expect(try Data(contentsOf: sequenceFileURL) == sequenceFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension LaunchPreparationTests {

    /// 計入幾次在開啟共用資料庫時終止的啟動
    ///
    /// - Parameters:
    ///   - count: 終止的次數
    ///   - device: 執行的裝置
    /// - Throws: 寫檔失敗時丟出錯誤
    func recordUnfinishedLaunches(_ count: Int, on device: MigrationTestDevice) throws {
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "2.7.0 (1)"
        )
        for _ in 1...count {
            try store.recordUnfinishedLaunch()
        }
    }

    /// 讀出檔案裡沒有做完準備的啟動次數
    ///
    /// - Parameter device: 要讀的裝置
    /// - Returns: 次數
    /// - Throws: 沒有序號檔時由 `#require` 丟出
    func unfinishedLaunchCount(on device: MigrationTestDevice) throws -> Int {
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "reader"
        )
        return try #require(store.sequences).unfinishedLaunchCount
    }
}
