//
//  SwitchAbortTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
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
        let firstLaunch = await device.launch()
        let issues = try await firstLaunch.sharedStatus().issues
        let countAfterFirstLaunch = device.summaries.count
        let attemptChecksum = device.state?.lastMismatchedLegacyChecksum
        try await firstLaunch.terminate()
        let secondLaunch = await device.launch()
        let countAfterSecondLaunch = device.summaries.count
        try await secondLaunch.terminate()
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "A0002")])
        let thirdLaunch = await device.launch()

        // Then
        for launch in [firstLaunch, secondLaunch, thirdLaunch] {
            #expect(Array(launch.gates.dropLast()) == [.checking, .preparing])
            #expect(launch.blockReason == .switchNotCompleted(.switchAborted))
            #expect(launch.preparedMode == .needsAttention(.switchAborted))
        }
        #expect(issues.filter { $0.code == "primarySwitchAborted" }.map(\.detail) == ["notEqual"])
        // 第一次是切換之前的匯入
        #expect(countAfterFirstLaunch == 2)
        #expect(countAfterSecondLaunch == 2)
        #expect(device.summaries.count == 3)
        #expect(attemptChecksum != nil)
        #expect(
            try await device.state?.lastMismatchedLegacyChecksum == device.legacyChecksum()
        )
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.unfinishedImportCount == 0)
        #expect(device.switchSummaries.map(\.outcomeCode) == ["notEqual", "notEqual", "notEqual"])
        try await thirdLaunch.terminate()
        try device.remove()
    }

    /// 驗證切換中止而阻擋時，之後要求的整理不執行，重新讀取狀態也不再匯入，兩邊的資料不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("切換中止而阻擋時，之後要求的工作都不改變資料", .timeLimit(.hangLimit))
    func makeRuntime_切換中止而阻擋_之後的工作都不改變資料() async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.rejectSharedCurrencies()
        try device.insert([
            CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestDevice.launchTime),
        ])
        let assembly = device.makeAssembly(at: MigrationTestDevice.switchTime)
        let service = assembly.makeRuntime().service
        let gate = await service.finishPreparing()
        let report = try #require(await service.refreshStatus().report)
        let summaryCount = device.allSummaries.count
        let legacyChecksum = try await device.legacyChecksum()

        // When
        service.send(.cleanUpAfterLaunch)
        service.send(.refreshReport)
        await service.waitUntilIdle()

        // Then
        let status = await service.refreshStatus()
        let block = LaunchBlock(
            reason: .switchNotCompleted(.switchAborted),
            legacyStore: .pending(orderCount: 1),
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
        let capacity = LockedValue<Int64>(1)
        let launch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.switchTime,
                readAvailableCapacity: { capacity.value }
            )
        )
        let blockReason = launch.blockReason
        let hasDatabase = FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path)
        let primaryStore = device.state?.primaryStore
        capacity.setValue(1_000_000_000)

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchNotCompleted(.insufficientSpace))
        )

        // Then
        #expect(blockReason == .switchNotCompleted(.insufficientSpace))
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
        let operations = device.makeAssembly(at: MigrationTestDevice.switchTime).makeOperations()
            .replacing(readProbes: [probe])

        // When
        let launch = await MigrationTestLaunch(operations)

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.switchAborted))
        #expect(launch.preparedMode == .needsAttention(.switchAborted))
        #expect(device.switchSummaries.map(\.outcomeCode) == ["resultsNotEqual"])
        #expect(device.summaries.count == 1)
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.lastMismatchedLegacyChecksum == nil)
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
        let launch = await device.launch()

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.sharedLedgerUnreadable))
        #expect(launch.preparedMode == .needsAttention(.sharedLedgerUnreadable))
        #expect(device.switchSummaries.map(\.outcomeCode) == ["comparisonNotRecorded"])
        #expect(device.state?.primaryStore == .swiftData)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證移開共用資料庫之後仍然記不下比對的結果時，維持同一個原因並說明沒有做成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_移開之後仍記不下比對的結果_說明沒有做成() async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.rejectComparisonRecords()
        let reason = LaunchBlockReason.switchNotCompleted(.sharedLedgerUnreadable)
        let launch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.switchTime,
                readAvailableCapacity: {
                    // 移開之後重新匯入才會檢查空間，這時新的共用資料庫已經建立
                    do {
                        try device.rejectComparisonRecords()
                    } catch {
                        Issue.record(error)
                    }
                    return 1_000_000_000
                }
            )
        )
        let gate = launch.status.gate

        // When
        _ = await launch.perform(.resolveBlock(.moveSharedLedgerAside, reason: reason))

        // Then
        var block = LaunchBlock(
            reason: reason,
            legacyStore: .pending(orderCount: 1),
            sharedOrderCount: 1
        )
        #expect(gate == .blocked(block))
        block.hasFailedResolution = true
        #expect(launch.status.gate == .blocked(block))
        #expect(try device.movedAsideDirectoryNames().count == 1)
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
        let launch = await device.launch(database: database)

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.legacyStoreUnavailable))
        #expect(launch.preparedMode == .needsAttention(.legacyStoreUnavailable))
        #expect(device.switchSummaries.map(\.outcomeCode) == ["legacyStoreUnreadable"])
        #expect(device.state?.primaryStore == .swiftData)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證讀不出共用資料庫的狀態時，可以清空才重新匯入；不可以清空時只比對，共用資料庫的內容不變
    ///
    /// - Parameter canRebuild: 是否可以清空共用資料庫再匯入
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("讀不出共用資料庫的狀態時，可以清空才重新匯入", arguments: [true, false])
    func run_讀不出共用資料庫的狀態_可以清空才匯入(canRebuild: Bool) async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.changeSharedOrders()
        let operations = device.makeAssembly(at: MigrationTestDevice.switchTime).makeOperations()
        operations.launch.legacyStore.open()
        try #require(await operations.ledger.open().status != nil)
        let orders = SharedOrderTestAccess(
            environment: operations.ledger.environment,
            makeUUID: { UUID() }
        )

        // When
        let outcome = await operations.launch.switching.run(
            from: .unreadable,
            canRebuild: canRebuild
        )

        // Then
        let isChangeKept = try await orders.fetchOrders().map(\.notes) == ["changed"]
        #expect(outcome == (canRebuild ? .switched : .aborted(.switchAborted)))
        #expect(isChangeKept == !canRebuild)
        #expect(device.summaries.count == (canRebuild ? 2 : 1))
        #expect(device.state?.primaryStore == (canRebuild ? .shared : .swiftData))
        try await operations.ledger.environment.object.close()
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
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: MigrationTestDevice.appVersion
        )
        try store.establish(from: .missing)
        for _ in 1...5 {
            try store.recordImportStart()
        }
        let firstLaunch = await device.launch()
        let firstReason = firstLaunch.blockReason
        try await firstLaunch.terminate()
        let launch = await device.launch()
        let automaticReason = launch.blockReason
        let automaticSummaryCount = device.allSummaries.count

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchNotCompleted(.repeatedInterruptions))
        )

        // Then
        #expect(firstReason == .switchNotCompleted(.repeatedInterruptions))
        #expect(automaticReason == .switchNotCompleted(.repeatedInterruptions))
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
        try await device.launch().terminate()
        let launch = await device.launch()
        let countBeforeRetry = device.summaries.count
        if isEqualAfterRebuild {
            try device.executeOnSharedDatabase("DROP TRIGGER changeOrders")
        }

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchNotCompleted(.switchAborted))
        )

        // Then
        // 第一次是切換之前的匯入，第二次是第一次切換的重建
        #expect(countBeforeRetry == 2)
        #expect(device.summaries.count == 3)
        #expect(
            launch.blockReason
                == (isEqualAfterRebuild ? nil : .switchNotCompleted(.switchAborted))
        )
        #expect(device.state?.primaryStore == (isEqualAfterRebuild ? .shared : .swiftData))
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension SwitchAbortTests {

    /// 建立已經匯入一筆訂單、還沒切換的裝置
    ///
    /// - Returns: 兩邊相同、以 SwiftData 為主的裝置
    /// - Throws: 建立裝置或關閉資料庫失敗時丟出錯誤
    func makeImportedDevice() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        return device
    }
}
