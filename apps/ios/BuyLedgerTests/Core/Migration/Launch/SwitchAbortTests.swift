//
//  SwitchAbortTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 切換中止、之後重試與重新檢查的單元測試，使用真正的兩個資料庫與狀態檔
struct SwitchAbortTests {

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
            #expect(launch.gates == [.checking, .preparing, .ready])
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

    /// 驗證中止之後只寫 SwiftData，每日比對與公式對照也不執行
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_切換中止之後_只寫SwiftData() async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.rejectSharedCurrencies()
        try device.insert([
            CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestDevice.launchTime),
        ])
        let launch = await device.launchSharedBuild()
        let comparisonCount = try await launch.sharedStatus().shadow.checkCount
        let orders = OrderMirror(
            database: device.makeDatabase(),
            mirroring: launch.mirroring,
            makeUUID: { UUID() }
        )

        // When
        try await orders.service.saveOrder(.fixture(id: "B0001"))
        await launch.operations.coordinator.waitUntilIdle()
        for request in [
            MigrationRequest.importLegacyStore, .compareStoresDaily, .compareStores, .checkFormulas,
        ] {
            _ = await launch.perform(request)
        }

        // Then
        let status = try await launch.sharedStatus()
        #expect(device.switchSummaries.map(\.outcomeCode) == ["currencyCacheNotCopied"])
        #expect(launch.status.mode == .needsAttention(.switchAborted))
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "B0001"])
        #expect(status.orderCount == 1)
        #expect(status.shadow.checkCount == comparisonCount)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Not enough space for the import
    /// 驗證空間不夠匯入時不建立共用資料庫，以現有的資料顯示主內容，清出空間後下次啟動就切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_空間不夠匯入_中止且下次啟動再切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])

        // When
        let launch = await device.launchSharedBuild(availableCapacity: 1)
        let hasDatabase = FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path)
        let primaryStore = device.state?.primaryStore
        try await launch.terminate()
        let nextLaunch = await device.launchSharedBuild()

        // Then
        #expect(launch.status.gate == .ready)
        #expect(launch.preparedMode == .needsAttention(.insufficientSpace))
        #expect(launch.operations.coordinator.primaryStore == .swiftData)
        #expect(!hasDatabase)
        #expect(primaryStore == .swiftData)
        #expect(nextLaunch.preparedMode == .sharedPrimary)
        try await nextLaunch.terminate()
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
        #expect(launch.status.gate == .ready)
        #expect(launch.preparedMode == .needsAttention(.legacyStoreUnavailable))
        #expect(device.switchSummaries.map(\.outcomeCode) == ["legacyStoreUnreadable"])
        #expect(device.state?.primaryStore == .swiftData)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Repeated interruptions stop the retries
    /// 驗證連續中斷五次之後不再自動切換，使用者重新檢查並重新啟動才再執行
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續中斷五次_重新檢查後下次啟動才切換() async throws {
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
        let launch = await device.launchSharedBuild()
        let summaryCount = device.allSummaries.count

        // When
        let mode = await launch.perform(.recheck)
        let permission = launch.operations.coordinator.permission
        try await launch.terminate()
        let nextLaunch = await device.launchSharedBuild()

        // Then
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .needsAttention(.repeatedInterruptions))
        #expect(summaryCount == 0)
        // 匯入完成，但切換要等下次啟動
        #expect(mode == .needsAttention(.switchAborted))
        #expect(permission == .primaryOnly)
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(nextLaunch.preparedMode == .sharedPrimary)
        try await nextLaunch.terminate()
        try device.remove()
    }

    /// 驗證使用者重新檢查之後，資料沒有改變時下次啟動也再重建一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_中止後重新檢查_下次啟動再重建() async throws {
        // Given
        let device = try await makeImportedDevice()
        try device.changeSharedOrdersAfterEachImport()
        let launch = await device.launchSharedBuild()

        // When
        _ = await launch.perform(.recheck)
        let attemptChecksum = device.state?.lastSwitchAttemptSourceChecksum
        let countAfterRecheck = device.summaries.count
        try await launch.terminate()
        let nextLaunch = await device.launchSharedBuild()

        // Then
        #expect(attemptChecksum == nil)
        #expect(countAfterRecheck == 3)
        #expect(device.summaries.count == 4)
        #expect(nextLaunch.preparedMode == .needsAttention(.switchAborted))
        try await nextLaunch.terminate()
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
