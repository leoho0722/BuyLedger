//
//  MigrationPreconditionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 啟動時匯入前提的單元測試，使用真正的共用資料庫、狀態檔與冷備份
struct MigrationPreconditionTests {

    // spectra-scenario: legacy-store-import / The store failed to open
    /// 驗證 SwiftData 沒有正常開啟時，不讀 SwiftData、不匯入，也不建立共用資料庫
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData沒有正常開啟_不匯入也不建立共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let database = LegacyDatabaseSpy(device.makeDatabase())
        let launch = await device.launch(
            device.makeAssembly(isLegacyStoreAvailable: false, database: database)
        )

        // When
        let mode = await launch.perform(.refreshReport)

        // Then
        #expect(launch.preparedMode == .needsAttention(.legacyStoreUnavailable))
        #expect(mode == .needsAttention(.legacyStoreUnavailable))
        #expect(database.readCount == 0)
        #expect(device.summaries.isEmpty)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        try await launch.terminate()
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

        // When
        let launch = await device.launch(
            device.makeAssembly(availableCapacity: availableCapacity)
        )

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.insufficientSpace))
        #expect(launch.preparedMode == .needsAttention(.insufficientSpace))
        #expect(try device.entryNames(in: device.locations.backupsDirectory).isEmpty)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        #expect(device.summaries.isEmpty)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證上次寫到一半的冷備份佔著空間時，先刪掉它再檢查空間，不會一直不能匯入
    ///
    /// - Throws: 建立裝置、建立目錄或刪除目錄失敗時丟出錯誤
    @Test
    func perform_寫到一半的冷備份佔著空間_先刪掉再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let unfinishedURL = device.locations.backupsDirectory.appending(path: ".partial-1")
        try FileManager.default.createDirectory(
            at: unfinishedURL,
            withIntermediateDirectories: true
        )

        // When
        let launch = await device.launch(
            device.makeAssembly(
                readAvailableCapacity: {
                    let isOccupied = FileManager.default.fileExists(atPath: unfinishedURL.path)
                    return isOccupied ? 1_000 : 1_000_000_000
                }
            )
        )

        // Then
        #expect(launch.status.gate == .ready)
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(!FileManager.default.fileExists(atPath: unfinishedURL.path))
        try await launch.terminate()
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

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.backupFailed))
        #expect(launch.preparedMode == .needsAttention(.backupFailed))
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        #expect(device.summaries.isEmpty)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / An import already completed
    /// 驗證切換之後只在 SwiftData 新增的訂單，不會讓下次啟動讀取或匯入 SwiftData
    ///
    /// - Throws: 建立裝置、寫入訂單或刪除目錄失敗時丟出錯誤
    @Test
    func perform_匯入完成後SwiftData又有新訂單_下次啟動不再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "A0002")])
        let database = LegacyDatabaseSpy(device.makeDatabase())

        // When
        let launch = await device.launchNextDay(database: database)
        let mode = await launch.perform(.cleanUpAfterLaunch)

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(mode == .sharedPrimary)
        #expect(database.readCount == 0)
        #expect(try await launch.sharedStatus().orderCount == 1)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The migration state records the shared database as primary
    /// 驗證狀態檔記錄以共用資料庫為主而它不見時，不匯入也不改寫狀態檔，使用者重試也一樣
    ///
    /// - Parameter request: 要執行的工作
    /// - Throws: 建立裝置、讀寫狀態檔或刪除目錄失敗時丟出錯誤
    @Test(
        arguments: [
            MigrationRequest.refreshReport,
            .resolveBlock(.retry, reason: .sharedUnavailable(.fileMissing)),
        ]
    )
    func perform_以共用資料庫為主_不匯入也不改寫狀態檔(request: MigrationRequest) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let stateData = Data(MigrationStateStoreTestSupport.sharedStateJSON.utf8)
        try stateData.write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(request)

        // Then
        #expect(launch.blockReason == .sharedUnavailable(.fileMissing))
        #expect(launch.preparedMode == .needsAttention(.sharedLedgerUnreadable))
        #expect(mode == .needsAttention(.sharedLedgerUnreadable))
        #expect(device.stateFileData == stateData)
        #expect(device.summaries.isEmpty)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔由較新版本寫入時，不匯入也不改寫狀態檔
    ///
    /// - Throws: 建立裝置、讀寫狀態檔或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔由較新版本寫入_不匯入也不改寫狀態檔() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let stateData = Data(#"{"schemaVersion": 2}"#.utf8)
        try stateData.write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(.resolveBlock(.retry, reason: .newerState))

        // Then
        #expect(launch.blockReason == .newerState)
        #expect(mode == .needsAttention(.newerStateFile))
        #expect(device.stateFileData == stateData)
        #expect(device.summaries.isEmpty)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The state file exists but cannot be read
    /// 驗證狀態檔讀不到時不匯入也不改寫，恢復後重試才匯入
    ///
    /// - Throws: 建立裝置、讀寫狀態檔或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔讀不到_恢復後重試才匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let stateURL = MigrationStateStoreTestSupport.stateFileURL(
            in: device.locations.rootDirectory
        )
        let stateData = Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8)
        try stateData.write(to: stateURL)
        try MigrationStateStoreTestSupport.setPermissions(0o000, at: stateURL)
        let launch = await device.launch(device.makeAssembly())
        let blockReason = try #require(launch.blockReason)
        try MigrationStateStoreTestSupport.setPermissions(0o644, at: stateURL)
        let dataAfterLaunch = try Data(contentsOf: stateURL)
        let summaryCount = device.allSummaries.count

        // When
        let mode = await launch.perform(.resolveBlock(.retry, reason: blockReason))

        // Then
        #expect(blockReason == .stateFileUnreadable(canRebuildFromLedger: false))
        #expect(launch.preparedMode == .needsAttention(.stateFileUnavailable))
        #expect(dataAfterLaunch == stateData)
        #expect(summaryCount == 0)
        #expect(mode == .sharedPrimary)
        #expect(device.summaries.map(\.outcome) == [.completed])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔寫不進去時不開始匯入，也不建立共用資料庫，使用者重試也一樣
    ///
    /// - Throws: 建立裝置、寫入狀態檔或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔寫不進去_不開始匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let stateData = Data(MigrationStateStoreTestSupport.swiftDataStateJSON.utf8)
        try stateData.write(
            to: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        var assembly = device.makeAssembly()
        assembly.makeStateStore = { directory, writerBuild in
            MigrationStateStoreTestSupport.makeStoreFailingStateWrite(
                in: directory,
                writerBuild: writerBuild,
                isFailing: { true }
            )
        }
        let launch = await device.launch(assembly)

        // When
        let mode = await launch.perform(
            .resolveBlock(.retry, reason: .switchNotCompleted(.stateFileUnavailable))
        )

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.stateFileUnavailable))
        #expect(launch.preparedMode == .needsAttention(.stateFileUnavailable))
        #expect(mode == .needsAttention(.stateFileUnavailable))
        #expect(device.stateFileData == stateData)
        #expect(device.summaries.isEmpty)
        #expect(
            !FileManager.default.fileExists(
                atPath: device.locations.sharedDatabaseDirectory.path
            )
        )
        try await launch.terminate()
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

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.sharedLedgerUnreadable))
        #expect(launch.preparedMode == .needsAttention(.sharedLedgerUnreadable))
        #expect(device.summaries.map(\.outcome) == [.ledgerUnavailable])
        try await launch.terminate()
        try device.remove()
    }
}
