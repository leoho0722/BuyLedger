//
//  SwitchInterruptionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 切換途中在每兩步之間終止，再以同一組檔案重新啟動的單元測試，使用真正的兩個資料庫與狀態檔
struct SwitchInterruptionTests {

    // MARK: - Properties

    /// 訂單的照片
    private let photo = Data([1, 2, 3])

    // spectra-scenario: primary-store-switch / Interrupted between the two records
    // spectra-scenario: primary-store-switch / Interrupted after the currency metadata was copied
    /// 驗證切換途中不論在哪一步終止，下次啟動都以共用資料庫為主，SwiftData 與幣別清單不變
    ///
    /// - Parameter stop: 在哪一步之後終止
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: SwitchStop.allCases)
    func perform_切換途中終止_下次啟動完成切換(stop: SwitchStop) async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(photos: [photo]),
                CurrencyMetadataRecord(code: "USD", lastUpdated: MigrationTestDevice.launchTime),
                CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestDevice.launchTime),
            ]
        )
        try await device.launchAfterImport().terminate()
        try device.changeSharedOrders()
        let checksum = try await device.legacyChecksum()
        try await stop.interruptSwitch(on: device)
        let progress = SwitchStop.Progress(
            isImported: try device.sharedMeta("importCompletedAt") != nil,
            hasCurrencyCache: try !device.sharedCurrencyCodes().isEmpty,
            primaryStore: device.state?.primaryStore,
            hasSwitchTime: try device.sharedMeta("primarySwitchedAt") != nil,
            unfinishedImportCount: device.state?.unfinishedImportCount
        )
        let relaunchTime = MigrationTestDevice.switchTime.addingTimeInterval(60)

        // When
        let launch = await device.launchSharedBuild(at: relaunchTime)

        // Then
        let isSwitchedBefore = stop.expectedProgress.primaryStore == .shared
        let switchedAt = EpochMilliseconds(
            isSwitchedBefore ? MigrationTestDevice.switchTime : relaunchTime
        )
        #expect(progress == stop.expectedProgress)
        #expect(
            launch.gates
                == (isSwitchedBefore ? [.checking, .ready] : [.checking, .preparing, .ready])
        )
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.switchedAt == switchedAt)
        #expect(device.state?.unfinishedImportCount == 0)
        #expect(try await launch.sharedStatus().switchedAt == switchedAt)
        #expect(try device.sharedCurrencyCodes() == ["TWD", "USD"])
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Interrupted between the two records
    /// 驗證共用資料庫記著上一次切換的時間時，啟動後改成狀態檔記錄的時間
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫的切換時間較舊_補寫成狀態檔的時間() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchSharedBuild().terminate()
        try device.setSharedMeta("primarySwitchedAt", to: "1000")

        // When
        let launch = await device.launchSharedBuild(at: MigrationTestDevice.landingTime)

        // Then
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(
            try await launch.sharedStatus().switchedAt
                == EpochMilliseconds(MigrationTestDevice.switchTime)
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A landing of the previous build was interrupted
    /// 驗證寫回到一半就再次升級時，啟動時清除寫回的進度並先對齊，SwiftData 改成和共用資料庫相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_寫回到一半再次升級_清除進度並先對齊() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchSharedBuild().terminate()
        try device.setSharedMeta("landingAttemptCount", to: "1")
        try device.setSharedMeta("landingBackupName", to: "landing-20261225T093015123Z")
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "B0001")])

        // When
        let launch = await device.launchSharedBuild(at: MigrationTestDevice.landingTime)

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(try await !launch.sharedStatus().landing.isUnfinished)
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(launch.operations.coordinator.suspicion == nil)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001"])
        try await launch.terminate()
        try device.remove()
    }
}
