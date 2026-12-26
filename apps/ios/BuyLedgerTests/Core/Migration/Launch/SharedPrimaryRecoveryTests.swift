//
//  SharedPrimaryRecoveryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 切換之後共用資料庫不能使用、由使用者選擇以舊資料繼續的單元測試，使用真正的兩個資料庫與狀態檔
struct SharedPrimaryRecoveryTests {

    // MARK: - Properties

    /// 兩邊都有的訂單
    private let orderIDs = ["A0001", "A0002"]

    // spectra-scenario: primary-store-switch / A truncated database file
    // spectra-scenario: primary-store-switch / The shared database file is missing
    // spectra-scenario: legacy-store-import / A missing completion marker after the switch
    /// 驗證每一種不能使用的情況都只顯示阻擋畫面：不匯入、不建立檔案，狀態檔與 SwiftData 都不變
    ///
    /// - Parameter damage: 不能使用的原因
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: SharedStoreDamage.allCases)
    func perform_共用資料庫不能使用_只顯示阻擋畫面(damage: SharedStoreDamage) async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try damage.apply(to: device)
        let checksum = try await device.legacyChecksum()
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()

        // When
        let launch = await device.launchSharedBuildNextDay()
        _ = await launch.perform(.importLegacyStore)

        // Then
        let block = LaunchBlock(
            reason: .sharedUnavailable(damage.cause),
            legacyOrderCount: 2,
            sharedOrderCount: damage.readableOrderCount(of: orderIDs.count)
        )
        #expect(launch.gates == [.checking, .blocked(block)])
        #expect(block.resolutions == [.retry, .continueWithLegacyStore])
        #expect(launch.operations.coordinator.permission == .primaryOnly)
        #expect(device.summaries.count == 1)
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The recorded primary store was never filled
    /// 驗證共用資料庫沒有匯入完成的標記時，不補寫切換的時間，SwiftData 也不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有匯入完成的標記_不補寫切換的時間() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try SharedStoreDamage.completionMarkerRemoved.apply(to: device)
        try device.setSharedMeta("primarySwitchedAt", to: nil)
        let checksum = try await device.legacyChecksum()

        // When
        let launch = await device.launchSharedBuildNextDay()

        // Then
        #expect(launch.blockReason == .sharedUnavailable(.importNotCompleted))
        #expect(try device.sharedMeta("primarySwitchedAt") == nil)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Continuing after repeated interruptions
    /// 驗證開啟共用資料庫連續終止後以舊資料繼續時，同一次啟動不開啟舊檔就移開，重新匯入並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("連續終止後以舊資料繼續，同一次啟動移開、匯入並切換")
    func perform_連續終止後以舊資料繼續_同一次啟動移開並切換() async throws {
        // Given
        let reason = LaunchBlockReason.sharedUnavailable(.repeatedInterruptions)
        let device = try await makeSwitchedDevice()
        let checksum = try await device.legacyChecksum()
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let stateStore = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "2.7.0 (1)"
        )
        for _ in 1...3 {
            try stateStore.recordUnfinishedLaunch()
        }
        let launch = await device.launchSharedBuildNextDay()

        // When
        _ = await launch.perform(.resolveBlock(.continueWithLegacyStore, reason: reason))

        // Then
        let status = try await launch.sharedStatus()
        let names = try device.movedAsideDirectoryNames()
        let movedName = try #require(names.first)
        let movedDatabaseURL = device.locations.rootDirectory
            .appending(path: movedName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(launch.gates.first == .checking)
        #expect(launch.status.gate == .ready)
        #expect(launch.status.mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(names == ["BuyLedger-shared-retired-20261225T093015123Z"])
        #expect(try Data(contentsOf: movedDatabaseURL) == databaseData)
        #expect(
            status.issues.filter { $0.code == "migrationMetaLost" }.map(\.reference) == names
        )
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Rebuilding from SwiftData after confirmation
    /// 驗證對齊連續中斷到上限之後，共用資料庫又不能使用時，以舊資料繼續仍在同一次啟動匯入並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("對齊連續中斷後以舊資料繼續，同一次啟動匯入並切換")
    func perform_對齊連續中斷後以舊資料繼續_同一次啟動切換() async throws {
        // Given
        let damage = SharedStoreDamage.fileTruncated
        let device = try await makeSwitchedDevice()
        let checksum = try await device.legacyChecksum()
        let stateStore = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "3.0.0 (1)"
        )
        for _ in 0..<MigrationMode.maximumUnfinishedImports {
            try stateStore.recordImportStart()
        }
        try damage.apply(to: device)
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .sharedUnavailable(damage.cause))
        )

        // Then
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.unfinishedImportCount == 0)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Rebuilding from SwiftData after confirmation
    /// 驗證確認之後備份 SwiftData、保留原本的共用資料庫、重新匯入並切換，之後繼續寫回
    ///
    /// - Parameter damage: 不能使用的原因
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: SharedStoreDamage.allCases)
    func perform_確認以舊資料繼續_保留原本的檔案並重新切換(damage: SharedStoreDamage) async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try damage.apply(to: device)
        let checksum = try await device.legacyChecksum()
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .sharedUnavailable(damage.cause))
        )

        // Then
        let state = try #require(device.state)
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(state.primaryStore == .shared)
        #expect(state.landedAt == EpochMilliseconds(MigrationTestDevice.landingTime))
        #expect(try #require(state.switchedAt) > EpochMilliseconds(MigrationTestDevice.landingTime))
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        #expect(
            try device.movedAsideDirectoryNames() == (
                damage == .directoryRemoved
                    ? []
                    : ["BuyLedger-shared-retired-20261225T093015123Z"]
            )
        )
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try await device.legacyChecksum() == checksum)
        #expect(try await launch.sharedChecksum() == checksum)
        let orders = launch.makeOrderService(for: device.makeDatabase())
        #expect(try await orders.fetchOrders().map(\.id).sorted() == orderIDs)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The recovery is interrupted
    /// 驗證確認之後不論在哪一步終止，下次啟動都接著移開並切換，SwiftData 的紀錄不變
    ///
    /// - Parameter stop: 在哪一步之後終止
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: ContinuationStop.allCases)
    func perform_以舊資料繼續途中終止_下次啟動接著完成(stop: ContinuationStop) async throws {
        // Given
        let damage = SharedStoreDamage.fileTruncated
        let reason = LaunchBlockReason.sharedUnavailable(damage.cause)
        let device = try await makeSwitchedDevice()
        try damage.apply(to: device)
        let checksum = try await device.legacyChecksum()
        try await stop.interruptContinuation(on: device, reason: reason, build: .shared)
        let progress = try ContinuationStop.Progress(device)

        // When
        let launch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )
        let blockReason = launch.blockReason
        if blockReason != nil {
            _ = await launch.perform(.resolveBlock(.continueWithLegacyStore, reason: reason))
        }

        // Then
        #expect(progress == stop.expectedProgress)
        #expect(blockReason == (stop == .backupWritten ? reason : nil))
        #expect(launch.status.gate == .ready)
        #expect(launch.status.mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try await device.legacyChecksum() == checksum)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try device.landingBackupNames().contains("landing-20261225T093015123Z"))
        #expect(try device.movedAsideDirectoryNames().count == 1)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension SharedPrimaryRecoveryTests {

    /// 建立已經以共用資料庫為主、兩邊各有兩筆訂單的裝置
    ///
    /// - Returns: 沒有啟動中的裝置
    /// - Throws: 建立裝置或關閉共用資料庫失敗時丟出錯誤
    func makeSwitchedDevice() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(
            inserting: orderIDs.map { MigrationTestDevice.makeOrderRecord(id: $0) }
        )
        let launch = await device.launchSharedBuild()
        #expect(launch.preparedMode == .sharedPrimary)
        try await launch.terminate()
        return device
    }
}
