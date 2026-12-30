//
//  PrimarySwitchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 改以共用資料庫為主的單元測試，使用真正的兩個資料庫與狀態檔
struct PrimarySwitchTests {

    // MARK: - Properties

    /// 訂單的照片
    private let photo = Data([1, 2, 3])

    // spectra-scenario: primary-store-switch / A clean switch
    /// 驗證兩邊相同時不重新匯入就切換，兩邊都記下切換與退役，之後只在共用資料庫的訂單也讀得到
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_兩邊相同_改以共用資料庫為主() async throws {
        // Given
        let device = try makeDevice()
        try await device.importLegacyStore()

        // When
        let launch = await device.launch()

        // Then
        let switchedAt = EpochMilliseconds(MigrationTestDevice.switchTime)
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.hasUnlandedSharedData == true)
        #expect(device.state?.switchedAt == switchedAt)
        #expect(try await launch.sharedStatus().switchedAt == switchedAt)
        let retirement = LegacyStoreRetirement(stoppedAt: switchedAt, dataThrough: switchedAt)
        #expect(device.state?.retirement == retirement)
        #expect(try await launch.sharedStatus().retirement == retirement)
        #expect(
            try await device.legacyChecksum() == device.sharedMeta("primarySwitchChecksum")
        )
        #expect(device.summaries.count == 1)
        #expect(device.switchSummaries.map(\.outcomeCode) == ["switched"])
        #expect(try device.sharedCurrencyCodes() == ["TWD", "USD"])

        try await launch.orders.putOrder(.fixture(id: "B0001"))
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == ["A0001", "B0001"])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: persistence-failure-recovery / A pending import opens the store once
    // spectra-scenario: persistence-failure-recovery / A switched device launches
    /// 驗證從沒有匯入過的裝置在主內容出現之前匯入並切換，SwiftData 只開啟一次；下次啟動不再開啟，也不顯示準備中
    ///
    /// - Parameter orderCount: SwiftData 的訂單筆數，用過之前的版本而沒有建立訂單時是 0
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [0, 1])
    func perform_沒有匯入過_匯入後切換(orderCount: Int) async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: (0..<orderCount).map {
                MigrationTestDevice.makeOrderRecord(id: "A\($0)", photos: [photo])
            }
        )
        let firstLaunch = await device.launch()
        let switchedAt = device.state?.switchedAt
        try await firstLaunch.terminate()

        // When
        let launch = await device.launch(at: MigrationTestDevice.nextDayTime)
        let mode = await launch.perform(.cleanUpAfterLaunch)

        // Then
        #expect(firstLaunch.gates == [.checking, .preparing, .ready])
        #expect(firstLaunch.preparedMode == .sharedPrimary)
        #expect(launch.gates == [.checking, .ready])
        #expect(mode == .sharedPrimary)
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(switchedAt == EpochMilliseconds(MigrationTestDevice.switchTime))
        #expect(device.state?.switchedAt == switchedAt)
        #expect(try await launch.sharedStatus().orderCount == orderCount)
        #expect(device.legacyStoreOpenings == [1, 0])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證兩邊的資料不同時重建一次，相同之後就切換，SwiftData 不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_兩邊不同_重建後切換() async throws {
        // Given
        let device = try makeDevice()
        try await device.importLegacyStore()
        try device.changeSharedOrders()
        let checksum = try await device.legacyChecksum()

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.summaries.count == 2)
        #expect(
            try await launch.sharedStatus().issues.map { [$0.code, $0.reference, $0.detail] }
                == [["shadowRecordMismatch", "A0001", "notes"]]
        )
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A damaged shared database before the switch
    /// 驗證切換之前發現共用資料庫毀損時，移開再重新匯入並切換，不需要使用者選擇
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_切換前共用資料庫毀損_移開後重新匯入並切換() async throws {
        // Given
        let device = try makeDevice()
        try await device.importLegacyStore()
        try SharedLedgerDamage.freePageCountChanged.apply(to: device)
        let checksum = try await device.legacyChecksum()

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.switchSummaries.map(\.outcomeCode) == ["switched"])
        #expect(try device.movedAsideDirectoryNames().count == 1)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A damaged shared database after the retained copies reached their limit
    /// 驗證切換之前發現毀損而保留的份數到了上限時阻擋，不切換也不移開；使用者重試就多保留一份，
    /// 同一次啟動重新匯入並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("切換前毀損而保留的份數到了上限時，重試移開後切換")
    func perform_切換前毀損而保留的份數到了上限_重試後同一次啟動切換() async throws {
        // Given
        let device = try makeDevice()
        try await device.importLegacyStore()
        try SharedLedgerDamage.freePageCountChanged.apply(to: device)
        let retiredNames = try device.makeMovedAsideDirectories(count: 3)
        let checksum = try await device.legacyChecksum()
        let launch = await device.launch()
        let blockReason = launch.blockReason
        let namesWhileBlocked = try device.movedAsideDirectoryNames()
        let storeWhileBlocked = device.state?.primaryStore
        let hasSwitchSummary = !device.switchSummaries.isEmpty

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .switchNotCompleted(.tooManyMovedAsideCopies))
        )

        // Then
        #expect(blockReason == .switchNotCompleted(.tooManyMovedAsideCopies))
        #expect(launch.preparedMode == .needsAttention(.tooManyMovedAsideCopies))
        #expect(namesWhileBlocked == retiredNames)
        #expect(storeWhileBlocked == .swiftData)
        #expect(!hasSwitchSummary)
        #expect(launch.status.gate == .ready)
        #expect(launch.status.mode == .sharedPrimary)
        #expect(try device.movedAsideDirectoryNames().count == 4)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The device clock moved backwards before the switch
    /// 驗證裝置的時間早於上次改回以 SwiftData 為主時，切換與退役的時間仍然比較晚；狀態檔遺失後推斷得出以共用資料庫為主
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_裝置時間往回調_切換時間仍晚於改回的時間() async throws {
        // Given
        let device = try makeDevice()
        try await device.switchToSharedLedger()
        try device.rollBackToLegacyStore()
        let landedAt = EpochMilliseconds(MigrationTestDevice.nextDayTime)
        try await device.launch().terminate()
        let switchedAt = try #require(device.state?.switchedAt)
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )

        // When
        let launch = await device.launch()

        // Then
        #expect(switchedAt > landedAt)
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.hasUnlandedSharedData == true)
        #expect(device.state?.isLegacyStoreRetired == true)
        #expect(device.switchSummaries.count == 2)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證為了保留共用資料庫而不能就地重建時，移開之後再切換一次就完成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_要保留共用資料庫_移開後再切換一次() async throws {
        // Given
        let device = try makeDevice()
        try await device.importLegacyStore()
        let stateStore = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: MigrationTestDevice.appVersion
        )
        try stateStore.recordKeepsLedgerOnRebuild(true)
        try device.changeSharedOrders()

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(
            device.switchSummaries.map(\.outcomeCode) == ["importNotCompleted", "switched"]
        )
        #expect(try device.movedAsideDirectoryNames().count == 1)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證 SwiftData 沒有訂單而共用資料庫有時先由使用者決定，選擇不還原並繼續之後才切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData沒有訂單_使用者同意後才切換() async throws {
        // Given
        let device = try makeDevice()
        try await device.importLegacyStore()
        try device.removeLegacyRecords(of: OrderRecord.self)
        let launch = await device.launch()
        let reason = try #require(launch.blockReason)
        let primaryStore = device.state?.primaryStore

        // When
        let mode = await launch.perform(.resolveBlock(.moveSharedLedgerAside, reason: reason))

        // Then
        #expect(reason == .legacyStoreEmpty(canRestore: true))
        #expect(primaryStore == .swiftData)
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.sharedStatus().orderCount == 0)
        #expect(try device.movedAsideDirectoryNames().count == 1)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension PrimarySwitchTests {

    /// 建立有一筆訂單與幣別快取的裝置
    ///
    /// - Returns: 還沒匯入過的裝置
    /// - Throws: 建立目錄、資料庫或寫入失敗時丟出錯誤
    func makeDevice() throws -> MigrationTestDevice {
        try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(photos: [photo]),
                CurrencyMetadataRecord(code: "USD", lastUpdated: MigrationTestDevice.launchTime),
                CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestDevice.launchTime),
            ]
        )
    }
}
