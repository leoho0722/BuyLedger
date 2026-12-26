//
//  LegacyStoreUnavailableTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// SwiftData 打不開時的單元測試：切換之後照常使用，兩邊都打不開或還沒切換時先復原它
struct LegacyStoreUnavailableTests {

    // spectra-scenario: primary-store-switch / SwiftData fails to open after the switch
    // spectra-scenario: persistence-failure-recovery / SwiftData fails to open after the switch
    /// 驗證切換之後 SwiftData 打不開時照常顯示主內容，存檔只進共用資料庫，不讀寫暫存的記憶體資料庫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData打不開_存檔只進共用資料庫() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let checksum = try await device.legacyChecksum()
        let database = LegacyDatabaseSpy(BuyLedgerDatabaseTestSupport.makeInMemoryDatabase())
        let launch = await device.launchSharedBuildNextDay(
            isLegacyStoreAvailable: false,
            database: database
        )
        let orders = launch.makeOrderService(for: database)

        // When
        try await orders.upsertOrder(.fixture(id: "B0001"))
        await launch.operations.coordinator.waitUntilIdle()
        let requests: [MigrationRequest] = [
            .importLegacyStore, .compareStoresDaily, .compareStores, .checkFormulas, .recheck,
            .refreshReport,
        ]
        for request in requests {
            _ = await launch.perform(request)
        }

        // Then
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.modes == [.notImported, .needsAttention(.writeBackUnavailable)])
        #expect(launch.status.report?.legacyRecordCounts == nil)
        #expect(launch.operations.coordinator.permission == .primaryOnly)
        #expect(try await orders.fetchOrders().map(\.id).sorted() == ["A0001", "B0001"])
        #expect(database.writeCount == 0)
        #expect(database.readCount == 0)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證 SwiftData 恢復正常之後，先比對並對齊才繼續寫回；打不開的期間沒有存檔時也一樣
    ///
    /// - Parameter savesOrder: 打不開的期間是否新增訂單
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_SwiftData恢復正常_對齊之後才繼續寫回(savesOrder: Bool) async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let degradedLaunch = await device.launchSharedBuildNextDay(
            isLegacyStoreAvailable: false,
            database: database
        )
        if savesOrder {
            try await degradedLaunch.makeOrderService(for: database)
                .upsertOrder(.fixture(id: "B0001"))
        }
        try await degradedLaunch.terminate()

        // When
        let launch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(device.alignmentSummaries.count == 1)
        #expect(
            try device.legacyPhotos().keys.sorted()
                == (savesOrder ? ["A0001", "B0001"] : ["A0001"])
        )
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Neither store can be opened
    /// 驗證兩個資料庫都打不開時只能重試或先復原 SwiftData，不改變任何檔案
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_兩個資料庫都打不開_只能重試或先復原SwiftData() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try SharedStoreDamage.fileTruncated.apply(to: device)
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()

        // When
        let launch = await device.launchSharedBuildNextDay(
            isLegacyStoreAvailable: false,
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )

        // Then
        let block = LaunchBlock(
            reason: .sharedUnavailable(.unreadable),
            isLegacyStoreAvailable: false
        )
        #expect(launch.gates == [.checking, .blocked(block)])
        #expect(block.resolutions == [.retry, .recoverLegacyStore])
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Neither the migration state file nor SwiftData can be used
    /// 驗證狀態檔讀不出來而 SwiftData 也打不開時只能重試，不改變任何檔案
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔讀不出來而SwiftData打不開_只能重試() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()
        let stateFileURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        try MigrationStateStoreTestSupport.setPermissions(0o000, at: stateFileURL)

        // When
        let launch = await device.launchSharedBuildNextDay(
            isLegacyStoreAvailable: false,
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        try MigrationStateStoreTestSupport.setPermissions(0o644, at: stateFileURL)

        // Then
        let block = LaunchBlock(reason: .stateFileUnavailable, isLegacyStoreAvailable: false)
        #expect(launch.gates == [.checking, .blocked(block)])
        #expect(block.resolutions == [.retry])
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證兩個資料庫都打不開、重試時只有共用資料庫恢復，就以它顯示主內容並只寫入它，下次啟動先對齊
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_只有共用資料庫恢復後重試_存檔只進共用資料庫且下次先對齊() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let returnSharedStore = try takeSharedStore(from: device)
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let degradedLaunch = await device.launchSharedBuildNextDay(
            isLegacyStoreAvailable: false,
            database: database
        )
        let reason = try #require(degradedLaunch.blockReason)
        try returnSharedStore()

        // When
        let mode = await degradedLaunch.perform(.resolveBlock(.retry, reason: reason))
        let gate = degradedLaunch.status.gate
        let permission = degradedLaunch.operations.coordinator.permission
        try await degradedLaunch.makeOrderService(for: database)
            .upsertOrder(.fixture(id: "B0001"))
        try await degradedLaunch.terminate()
        let launch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )

        // Then
        #expect(reason == .sharedUnavailable(.fileMissing))
        #expect(gate == .ready)
        #expect(mode == .needsAttention(.writeBackUnavailable))
        #expect(permission == .primaryOnly)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "B0001"])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證兩個資料庫都打不開時復原了 SwiftData，之後共用資料庫恢復，下次啟動就先對齊而填回訂單
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_復原SwiftData之後共用資料庫恢復_對齊而填回訂單() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let returnSharedStore = try takeSharedStore(from: device)
        let blockedLaunch = await device.launchSharedBuildNextDay(
            isLegacyStoreAvailable: false,
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        try await blockedLaunch.terminate()
        let recovery = BuyLedgerDatabase(
            modelContainer: device.container,
            storeLocation: .directory(device.locations.rootDirectory)
        )
        _ = try #require(try await recovery.quarantineStore())
        let recoveredDevice = try device.reopeningLegacyStore()
        try returnSharedStore()

        // When
        let launch = await recoveredDevice.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )

        // Then
        #expect(launch.status.gate == .ready)
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(try recoveredDevice.legacyPhotos().keys.sorted() == ["A0001"])
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Neither store can be opened
    /// 驗證復原 SwiftData 並重新啟動後，可以用空白的資料繼續，兩個原本的資料庫都還在
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_復原SwiftData後以空白的資料繼續_保留兩個原本的資料庫() async throws {
        // Given
        let damage = SharedStoreDamage.fileTruncated
        let device = try await makeSwitchedDevice()
        try damage.apply(to: device)
        let sharedFileData = try Data(contentsOf: device.sharedDatabaseURL)
        let recovery = BuyLedgerDatabase(
            modelContainer: device.container,
            storeLocation: .directory(device.locations.rootDirectory)
        )
        let recoveredDirectory = try #require(try await recovery.quarantineStore())
        let recoveredDevice = try device.reopeningLegacyStore()
        let launch = await recoveredDevice.launchSharedBuildNextDay()
        let reason = try #require(launch.blockReason)

        // When
        let mode = await launch.perform(.resolveBlock(.continueWithLegacyStore, reason: reason))

        // Then
        let retiredName = try #require(try recoveredDevice.movedAsideDirectoryNames().first)
        let retiredFileURL = device.locations.rootDirectory
            .appending(path: retiredName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(reason == .sharedUnavailable(damage.cause))
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(try await launch.sharedStatus().orderCount == 0)
        #expect(try recoveredDevice.legacyPhotos().isEmpty)
        #expect(
            FileManager.default.fileExists(
                atPath: recoveredDirectory.appending(path: "BuyLedger.store").path
            )
        )
        #expect(try Data(contentsOf: retiredFileURL) == sharedFileData)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / SwiftData cannot be opened before the switch
    // spectra-scenario: honest-state-feedback / Volatile fallback is never presented as normal operation
    /// 驗證還沒切換而 SwiftData 打不開時，要求先復原它，不匯入也不顯示主內容
    ///
    /// - Parameter hasLaunchedBefore: 之前是否啟動過，狀態檔已經記著以 SwiftData 為主
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_還沒切換而SwiftData打不開_要求先復原(hasLaunchedBefore: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        if hasLaunchedBefore {
            try await device.launch(device.makeAssembly()).terminate()
        }
        let database = LegacyDatabaseSpy(BuyLedgerDatabaseTestSupport.makeInMemoryDatabase())
        let assembly = device.makeAssembly(
            buildPrimaryStore: .shared,
            isLegacyStoreAvailable: false,
            database: database
        )

        // When
        let initialGate = assembly.makeOperations().launch.initialGate
        let launch = await device.launch(assembly)

        // Then
        #expect(initialGate == (hasLaunchedBefore ? .legacyStoreUnavailable : .checking))
        #expect(launch.status.gate == .legacyStoreUnavailable)
        #expect(launch.status.mode == .needsAttention(.legacyStoreUnavailable))
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.summaries.isEmpty)
        #expect(database.readCount == 0)
        #expect(database.writeCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證第一個畫面的關卡：已經切換時等準備的結果，狀態檔較新時只要求較新的版本
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func initialGate_SwiftData打不開_依狀態檔決定() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let assembly = device.makeAssembly(
            buildPrimaryStore: .shared,
            isLegacyStoreAvailable: false
        )

        // When
        let switchedGate = assembly.makeOperations().launch.initialGate
        try Data(#"{"schemaVersion": 2, "primaryStore": "remote"}"#.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        let newerGate = assembly.makeOperations().launch.initialGate

        // Then
        #expect(switchedGate == .checking)
        #expect(newerGate == .blocked(LaunchBlock(reason: .newerState)))
        try device.remove()
    }
}

// MARK: - Private Method

private extension LegacyStoreUnavailableTests {

    /// 建立已經以共用資料庫為主、兩邊各有一筆訂單的裝置
    ///
    /// - Returns: 沒有啟動中的裝置
    /// - Throws: 建立裝置或關閉共用資料庫失敗時丟出錯誤
    func makeSwitchedDevice() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchSharedBuild()
        #expect(launch.preparedMode == .sharedPrimary)
        try await launch.terminate()
        return device
    }

    /// 拿走共用資料庫的檔案，之後可以放回原位
    ///
    /// - Parameter device: 沒有啟動中的裝置
    /// - Returns: 把檔案放回原位的操作
    /// - Throws: 搬移失敗時丟出錯誤
    func takeSharedStore(from device: MigrationTestDevice) throws -> () throws -> Void {
        let directory = device.locations.sharedDatabaseDirectory
        let temporaryDirectory = device.locations.rootDirectory.appending(path: "Taken")
        try FileManager.default.moveItem(at: directory, to: temporaryDirectory)
        return {
            try FileManager.default.moveItem(at: temporaryDirectory, to: directory)
        }
    }
}
