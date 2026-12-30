//
//  LegacyStoreUnavailableTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// SwiftData 打不開時的單元測試：切換之後完全不開啟它，還沒切換時先復原它
struct LegacyStoreUnavailableTests {

    // spectra-scenario: persistence-failure-recovery / SwiftData is not opened after the switch
    /// 驗證切換之後 SwiftData 的檔案讀不出來時照常顯示主內容，整次啟動都不開啟它
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_切換後SwiftData讀不出來_照常使用而且不開啟它() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let database = LegacyDatabaseSpy(BuyLedgerDatabaseTestSupport.makeInMemoryDatabase())
        let launch = await device.launchNextDay(
            isLegacyStoreAvailable: false,
            database: database
        )

        // When
        try await launch.orders.putOrder(.fixture(id: "B0001"))
        for request in [MigrationRequest.cleanUpAfterLaunch, .refreshReport] {
            _ = await launch.perform(request)
        }

        // Then
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.modes == [.notImported, .sharedPrimary])
        #expect(launch.status.report?.legacyRecordCounts == nil)
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == ["A0001", "B0001"])
        #expect(database.writeCount == 0)
        #expect(database.readCount == 0)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / SwiftData cannot be opened before the switch
    // spectra-scenario: honest-state-feedback / Volatile fallback is never presented as normal operation
    /// 驗證還沒切換而 SwiftData 打不開時，只嘗試開啟一次就要求先復原它，不匯入也不顯示主內容
    ///
    /// - Parameter hasLaunchedBefore: 之前是否啟動過，狀態檔已經記著以 SwiftData 為主
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_還沒切換而SwiftData打不開_要求先復原(hasLaunchedBefore: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        if hasLaunchedBefore {
            try await device.importLegacyStore()
        }
        let database = LegacyDatabaseSpy(BuyLedgerDatabaseTestSupport.makeInMemoryDatabase())
        let assembly = device.makeAssembly(
            isLegacyStoreAvailable: false,
            database: database
        )

        // When
        let initialGate = assembly.makeOperations().launch.initialGate
        let launch = await device.launch(assembly)

        // Then
        #expect(initialGate == .checking)
        #expect(launch.gates == [.checking, .legacyStoreUnavailable])
        #expect(launch.status.mode == .needsAttention(.legacyStoreUnavailable))
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.switchSummaries.isEmpty)
        #expect(database.readCount == 0)
        #expect(database.writeCount == 0)
        #expect(device.legacyStoreOpenings.last == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The legacy orders cannot be read during the switch
    /// 驗證復原 SwiftData 之後重新啟動時以空白帳本開始，備份目錄保留原本打不開的檔案
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_復原SwiftData並重新啟動_從空白開始並保留原本的檔案() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let blockedLaunch = await device.launch(isLegacyStoreAvailable: false)
        let blockedGate = blockedLaunch.status.gate
        try await blockedLaunch.terminate()
        let storeDirectory = device.locations.rootDirectory
        let recovery = BuyLedgerDatabase(
            modelContainer: device.container,
            resolveStoreDirectory: { storeDirectory }
        )
        let recoveredDirectory = try #require(try await recovery.quarantineStore())

        // When
        let launch = await device.launchNextDay()

        // Then
        #expect(blockedGate == .legacyStoreUnavailable)
        #expect(launch.status.gate == .ready)
        #expect(launch.status.legacyData == .absent)
        #expect(try await launch.sharedStatus().orderCount == 0)
        #expect(!device.hasLegacyStoreFile)
        #expect(device.legacyStoreOpenings == [1, 0])
        #expect(
            FileManager.default.fileExists(
                atPath: recoveredDirectory.appending(path: "BuyLedger.store").path
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證第一個畫面的關卡：SwiftData 打不開也等準備的結果，狀態檔較新時直接阻擋
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func initialGate_SwiftData打不開_依狀態檔決定() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let assembly = device.makeAssembly(isLegacyStoreAvailable: false)

        // When
        let switchedGate = assembly.makeOperations().launch.initialGate
        try Data(#"{"schemaVersion": 2, "primaryStore": "remote"}"#.utf8).write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        let newerGate = assembly.makeOperations().launch.initialGate

        // Then
        #expect(switchedGate == .checking)
        #expect(newerGate == .blocked(LaunchBlock(reason: .newerState)))
        #expect(device.legacyStoreOpenings.last == 0)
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
        try await device.switchToSharedLedger()
        return device
    }
}
