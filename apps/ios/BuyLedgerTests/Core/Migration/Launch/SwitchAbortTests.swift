//
//  SwitchAbortTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// 切換中止後阻擋、之後的啟動與使用者重試的單元測試，使用真正的兩個資料庫與狀態檔
struct SwitchAbortTests {

    // MARK: - Tests

    // spectra-scenario: primary-store-switch / The stores cannot be reconciled
    // spectra-scenario: primary-store-switch / Retrying with unchanged data
    /// 驗證重建之後仍然不同時維持以 SwiftData 為主；下次啟動資料沒有改變就只比對，改變了才再重建
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_重建後仍然不同_中止且資料改變才再重建() async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.changeSharedOrdersAfterEachImport()

        // When
        let firstLaunch = await device.launchSharedBuild()
        let issues = try await firstLaunch.sharedStatus().issues
        let countAfterFirstLaunch = device.summaries.count
        let attemptChecksum = device.state?.lastSwitchAttemptSourceChecksum
        try await firstLaunch.terminate()
        let secondLaunch = await device.launchSharedBuild()
        let countAfterSecondLaunch = device.summaries.count
        try await secondLaunch.terminate()
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "A0002")])
        let thirdLaunch = await device.launchSharedBuild()

        // Then
        for launch in [firstLaunch, secondLaunch, thirdLaunch] {
            #expect(Array(launch.gates.dropLast()) == [.checking, .preparing])
            #expect(launch.blockReason == .switchAborted(.switchAborted))
            #expect(launch.preparedMode == .needsAttention(.switchAborted))
            #expect(launch.operations.coordinator.primaryStore == .swiftData)
            #expect(launch.operations.coordinator.permission == .primaryOnly)
        }
        #expect(issues.filter { $0.code == "primarySwitchAborted" }.map(\.detail) == ["notEqual"])
        // 第一次是 2.7.0 的匯入
        #expect(countAfterFirstLaunch == 2)
        #expect(countAfterSecondLaunch == 2)
        #expect(device.summaries.count == 3)
        #expect(attemptChecksum != nil)
        #expect(
            try await device.state?.lastSwitchAttemptSourceChecksum == device.legacyChecksum()
        )
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.unfinishedImportCount == 0)
        #expect(device.switchSummaries.map(\.outcomeCode) == ["notEqual", "notEqual", "notEqual"])
        try await thirdLaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / A comparison is requested while a blocking screen is shown
    /// 驗證切換中止而阻擋時，之後要求的匯入、比對、公式對照與重新檢查都不執行，兩邊的資料不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("切換中止而阻擋時，之後要求的工作都不執行", .timeLimit(.minutes(1)))
    func makeRuntime_切換中止而阻擋_之後的工作都不執行() async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.rejectSharedCurrencies()
        try device.insert([
            CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestDevice.launchTime),
        ])
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        let service = assembly.makeRuntime().service
        let gate = await service.finishPreparing()
        let report = try #require(await service.refreshedStatus().report)
        let summaryCount = device.allSummaries.count
        let legacyChecksum = try await device.legacyChecksum()
        let requests: [MigrationRequest] = [
            .importLegacyStore, .compareStoresDaily, .compareStores, .checkFormulas, .recheck,
        ]

        // When
        for request in requests {
            service.send(request)
        }
        await service.waitUntilIdle()

        // Then
        let status = await service.refreshedStatus()
        let block = LaunchBlock(
            reason: .switchAborted(.switchAborted),
            legacyOrderCount: 1,
            sharedOrderCount: 1
        )
        #expect(gate == .blocked(block))
        #expect(status.gate == .blocked(block))
        #expect(status.mode == .needsAttention(.switchAborted))
        #expect(status.report == report)
        #expect(device.switchSummaries.map(\.outcomeCode) == ["currencyCacheNotCopied"])
        #expect(device.allSummaries.count == summaryCount)
        #expect(try await device.legacyChecksum() == legacyChecksum)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Not enough space for the import
    // spectra-scenario: primary-store-switch / A retry succeeds
    /// 驗證空間不夠匯入時阻擋且不建立共用資料庫，清出空間後重試在同一次啟動匯入並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("空間不足時阻擋，清出空間後重試就切換")
    func perform_空間不夠匯入_阻擋且重試後切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let capacity = LockIsolated<Int64>(1)
        let launch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.switchTime,
                buildPrimaryStore: .shared,
                readAvailableCapacity: { capacity.value }
            )
        )
        let blockReason = launch.blockReason
        let hasDatabase = FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path)
        let primaryStore = device.state?.primaryStore
        capacity.setValue(1_000_000_000)

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.insufficientSpace))
        )

        // Then
        #expect(blockReason == .switchAborted(.insufficientSpace))
        #expect(launch.preparedMode == .needsAttention(.insufficientSpace))
        #expect(!hasDatabase)
        #expect(primaryStore == .swiftData)
        #expect(launch.status.gate == .ready)
        #expect(launch.status.mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.sharedStatus().orderCount == 1)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證資料相同而只有讀取的結果不同時，不重建也不切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_只有讀取的結果不同_不重建就中止() async throws {
        // Given
        let device = try await makeImportedDevice()
        let probe = LedgerReadProbe(operationName: "fetchOrders") {
            { .unknown }
        }
        let operations = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        .makeOperations()
        .replacing(readProbes: [probe])

        // When
        let launch = await MigrationTestLaunch(operations)

        // Then
        #expect(launch.blockReason == .switchAborted(.switchAborted))
        #expect(launch.preparedMode == .needsAttention(.switchAborted))
        #expect(device.switchSummaries.map(\.outcomeCode) == ["resultsNotEqual"])
        #expect(device.summaries.count == 1)
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.lastSwitchAttemptSourceChecksum == nil)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證記不下比對的結果時不切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_記不下比對的結果_不切換() async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.rejectComparisonRecords()

        // When
        let launch = await device.launchSharedBuild()

        // Then
        #expect(launch.blockReason == .switchAborted(.sharedDatabaseUnreadable))
        #expect(launch.preparedMode == .needsAttention(.sharedDatabaseUnreadable))
        #expect(device.switchSummaries.map(\.outcomeCode) == ["comparisonNotRecorded"])
        #expect(device.state?.primaryStore == .swiftData)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證比對時讀不出 SwiftData 就不切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_比對時讀不出SwiftData_不切換() async throws {
        // Given
        let device = try await makeImportedDevice()
        // 第一次讀取用來計算訂單的筆數
        let database = LegacyDatabaseSpy(device.makeDatabase(), failingFromRead: 2)

        // When
        let launch = await device.launchSharedBuild(database: database)

        // Then
        #expect(launch.blockReason == .switchAborted(.legacyStoreUnavailable))
        #expect(launch.preparedMode == .needsAttention(.legacyStoreUnavailable))
        #expect(device.switchSummaries.map(\.outcomeCode) == ["legacyStoreUnreadable"])
        #expect(device.state?.primaryStore == .swiftData)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Repeated interruptions stop the retries
    /// 驗證匯入連續中斷五次之後阻擋，之後的啟動也不自動切換，使用者重試在同一次啟動匯入並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("匯入連續中斷五次之後只有使用者重試才切換")
    func perform_連續中斷五次_重試才切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launch(device.makeAssembly()).terminate()
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "2.7.0 (1)"
        )
        for _ in 1...5 {
            try store.recordImportStart()
        }
        let firstLaunch = await device.launchSharedBuild()
        let firstReason = firstLaunch.blockReason
        try await firstLaunch.terminate()
        let launch = await device.launchSharedBuild()
        let automaticReason = launch.blockReason
        let automaticSummaryCount = device.allSummaries.count

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedInterruptions))
        )

        // Then
        #expect(firstReason == .switchAborted(.repeatedInterruptions))
        #expect(automaticReason == .switchAborted(.repeatedInterruptions))
        #expect(automaticSummaryCount == 0)
        #expect(launch.status.gate == .ready)
        #expect(launch.status.mode == .sharedPrimary)
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(device.state?.primaryStore == .shared)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The user retries with unchanged data
    /// 驗證資料不同而中止之後，自動啟動不重建，使用者重試只重建一次，兩邊相同才切換
    ///
    /// - Parameter isEqualAfterRebuild: 重建之後兩邊是否相同
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("中止後自動啟動不重建，使用者重試只重建一次", arguments: [true, false])
    func perform_中止後使用者重試_只重建一次(isEqualAfterRebuild: Bool) async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.changeSharedOrdersAfterEachImport()
        try await device.launchSharedBuild().terminate()
        let launch = await device.launchSharedBuild()
        let countBeforeRetry = device.summaries.count
        if isEqualAfterRebuild {
            try device.executeOnSharedDatabase("DROP TRIGGER changeOrders")
        }

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.switchAborted))
        )

        // Then
        // 第一次是 2.7.0 的匯入，第二次是第一次切換的重建
        #expect(countBeforeRetry == 2)
        #expect(device.summaries.count == 3)
        #expect(
            launch.blockReason
                == (isEqualAfterRebuild ? nil : .switchAborted(.switchAborted))
        )
        #expect(device.state?.primaryStore == (isEqualAfterRebuild ? .shared : .swiftData))
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension SwitchAbortTests {

    /// 建立已經由 2.7.0 匯入一筆訂單的裝置
    ///
    /// - Returns: 兩邊相同、以 SwiftData 為主的裝置
    /// - Throws: 建立裝置或關閉資料庫失敗時丟出錯誤
    func makeImportedDevice() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        return device
    }
}
