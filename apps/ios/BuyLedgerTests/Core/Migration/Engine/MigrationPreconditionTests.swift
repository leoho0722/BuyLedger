//
//  MigrationPreconditionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 匯入前提的單元測試，使用真正的共用資料庫、狀態檔與冷備份
struct MigrationPreconditionTests {

    // spectra-scenario: legacy-store-import / The store failed to open
    /// 驗證 SwiftData 沒有正常開啟時，不讀 SwiftData、不匯入，也不建立共用資料庫與狀態檔
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData沒有正常開啟_不匯入也不建立檔案() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let database = LegacyDatabaseSpy(device.makeDatabase())
        let assembly = device.makeAssembly(isLegacyStoreAvailable: false, database: database)
        let launch = await device.launch(assembly)

        // When
        let mode = await launch.operations.perform(.importLegacyStore)

        // Then
        #expect(launch.mode == .needsAttention(.legacyStoreUnavailable))
        #expect(mode == .needsAttention(.legacyStoreUnavailable))
        #expect(database.readCount == 0)
        #expect(device.stateAccess == .notEstablished)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        try await launch.operations.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Not enough free space
    /// 驗證空間不足或讀不到剩餘空間時，不備份、不匯入，也不建立共用資料庫
    ///
    /// - Parameter availableCapacity: 裝置剩下的空間
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test(arguments: [1_000, nil] as [Int64?])
    func perform_空間不足_不備份也不建立共用資料庫(availableCapacity: Int64?) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let assembly = device.makeAssembly(availableCapacity: availableCapacity)
        let launch = await device.launch(assembly)

        // When
        let mode = await launch.operations.perform(.importLegacyStore)

        // Then
        #expect(launch.mode == .notImported)
        #expect(mode == .needsAttention(.insufficientSpace))
        #expect(try device.entryNames(in: device.locations.backupsDirectory).isEmpty)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        #expect(device.summaries.isEmpty)
        try await launch.operations.terminate()
        try device.remove()
    }

    /// 驗證寫不出冷備份時不匯入，也不建立共用資料庫
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_冷備份寫不出來_不建立共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        // 備份目錄的位置已經有一個檔案，備份就建立不起來
        try Data().write(to: device.locations.backupsDirectory)
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.operations.perform(.importLegacyStore)

        // Then
        #expect(mode == .needsAttention(.backupFailed))
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        #expect(device.summaries.isEmpty)
        try await launch.operations.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / An import already completed
    /// 驗證匯入完成之後才新增的訂單，不會讓下次啟動再匯入一次
    ///
    /// - Throws: 建立裝置、寫入訂單或刪除目錄失敗時丟出錯誤
    @Test
    func perform_匯入完成後又新增訂單_下次啟動不再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launch(device.makeAssembly())
        #expect(await firstLaunch.operations.perform(.importLegacyStore) == .imported)
        try await firstLaunch.operations.terminate()
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "A0002")])
        let database = LegacyDatabaseSpy(device.makeDatabase())
        let secondLaunch = await device.launch(device.makeAssembly(database: database))

        // When
        let mode = await secondLaunch.operations.perform(.importLegacyStore)

        // Then
        let status = try #require(await secondLaunch.operations.ledger.status())
        #expect(secondLaunch.mode == .imported)
        #expect(mode == .imported)
        #expect(database.readCount == 0)
        #expect(status.recordCounts[.order] == 1)
        #expect(device.summaries.count == 1)
        try await secondLaunch.operations.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The migration state records the shared database as primary
    /// 驗證狀態檔記錄以共用資料庫為主時，不匯入也不改寫狀態檔，重新檢查也一樣
    ///
    /// - Parameter request: 要執行的工作
    /// - Throws: 建立裝置、讀寫狀態檔或刪除目錄失敗時丟出錯誤
    @Test(arguments: [MigrationRequest.importLegacyStore, .recheck])
    func perform_以共用資料庫為主_不匯入也不改寫狀態檔(request: MigrationRequest) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let stateURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        let stateData = Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8)
        try stateData.write(to: stateURL)
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.operations.perform(request)

        // Then
        #expect(launch.mode == .needsAttention(.sharedStoreIsPrimary))
        #expect(mode == .needsAttention(.sharedStoreIsPrimary))
        #expect(try Data(contentsOf: stateURL) == stateData)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        try await launch.operations.terminate()
        try device.remove()
    }

    /// 驗證狀態檔由較新版本寫入時，不匯入也不改寫狀態檔
    ///
    /// - Throws: 建立裝置、讀寫狀態檔或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔由較新版本寫入_不匯入也不改寫狀態檔() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let stateURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        let stateData = Data(#"{"schemaVersion": 2}"#.utf8)
        try stateData.write(to: stateURL)
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.operations.perform(.importLegacyStore)

        // Then
        #expect(mode == .needsAttention(.newerStateFile))
        #expect(try Data(contentsOf: stateURL) == stateData)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        try await launch.operations.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The state file exists but cannot be read
    /// 驗證狀態檔讀不到時不匯入也不改寫，恢復後重新檢查才匯入
    ///
    /// - Throws: 建立裝置、讀寫狀態檔或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔讀不到_恢復後重新檢查才匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let stateURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        let stateData = Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8)
        try stateData.write(to: stateURL)
        try MigrationStateStoreTestSupport.setPermissions(0o000, at: stateURL)
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.operations.perform(.importLegacyStore)
        try MigrationStateStoreTestSupport.setPermissions(0o644, at: stateURL)
        let dataAfterImport = try Data(contentsOf: stateURL)
        let recheckedMode = await launch.operations.perform(.recheck)

        // Then
        #expect(dataAfterImport == stateData)
        #expect(launch.mode == .needsAttention(.stateFileUnavailable))
        #expect(mode == .needsAttention(.stateFileUnavailable))
        #expect(recheckedMode == .imported)
        #expect(device.summaries.map(\.outcome) == [.completed])
        try await launch.operations.terminate()
        try device.remove()
    }

    /// 驗證啟動後狀態檔寫不進去時不開始匯入，不讀 SwiftData 也不建立共用資料庫
    ///
    /// - Parameter request: 要執行的工作
    /// - Throws: 建立裝置、替換狀態檔或刪除目錄失敗時丟出錯誤
    @Test(arguments: [MigrationRequest.importLegacyStore, .recheck])
    func perform_狀態檔寫不進去_不開始匯入(request: MigrationRequest) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let database = LegacyDatabaseSpy(device.makeDatabase())
        let launch = await device.launch(device.makeAssembly(database: database))
        let directory = device.locations.rootDirectory
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: directory)
        )
        // 狀態檔的位置變成目錄，之後的寫入都會失敗
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: directory)

        // When
        let mode = await launch.operations.perform(request)

        // Then
        #expect(launch.mode == .notImported)
        #expect(mode == .needsAttention(.stateFileUnavailable))
        #expect(database.readCount == 0)
        #expect(device.summaries.isEmpty)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        try await launch.operations.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫建立不起來時需要處理，不會一直重試
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫建立不起來_需要處理() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        // 共用資料庫目錄的位置已經有一個檔案
        try Data().write(to: device.locations.sharedDatabaseDirectory)
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.operations.perform(.importLegacyStore)

        // Then
        #expect(mode == .needsAttention(.sharedDatabaseUnreadable))
        #expect(device.summaries.map(\.outcome) == [.ledgerUnavailable])
        try await launch.operations.terminate()
        try device.remove()
    }
}
