//
//  ColdBackupRetentionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `ColdBackupRetention` 的單元測試，在有真正檔案的裝置上啟動，或直接指定狀態檔的內容
struct ColdBackupRetentionTests {

    // MARK: - Properties

    /// 之前的版本留下的冷備份
    private static let previousBackupNames = [
        "alignment-20261224T120000000Z",
        "landing-20261224T130000000Z",
    ]

    // MARK: - Tests

    // spectra-scenario: legacy-store-import / Before 30 days
    /// 驗證停止寫回還沒滿 30 天時啟動，全部冷備份都保留
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_停止寫回29天_保留全部冷備份() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let previousNames = try backupNames(on: device)

        // When
        let launch = await device.launch(at: Self.time(after: 29))
        _ = await launch.perform(.cleanUpAfterLaunch)

        // Then
        #expect(launch.status.gate == .ready)
        #expect(previousNames.count == 3)
        #expect(try backupNames(on: device) == previousNames)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / After 30 days
    /// 驗證停止寫回滿 30 天後啟動，只刪掉可以取代的冷備份，原始備份、移開的資料庫與帳本都不變
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_停止寫回31天_只留下原始備份與移開的資料庫() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        let originalNames = try device.backupNames(withPrefix: "original-")
        let movedNames = try device.makeMovedAsideDirectories(count: 1)

        // When
        let launch = await device.launch(at: Self.time(after: 31))
        _ = await launch.perform(.cleanUpAfterLaunch)

        // Then
        #expect(launch.status.gate == .ready)
        #expect(originalNames.count == 1)
        #expect(try backupNames(on: device) == originalNames)
        #expect(try device.movedAsideDirectoryNames() == movedNames)
        #expect(try await launch.orders.fetchOrders().map(\.id) == ["A0001"])
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / No switch recorded
    /// 驗證匯入完成而一直沒有切換的裝置，過了 40 天仍保留全部冷備份
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有切換過而滿40天_保留全部冷備份() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try device.changeSharedOrdersAfterEachImport()
        try writePreviousBackups(on: device)
        let previousNames = try backupNames(on: device)

        // When
        let launch = await device.launch(at: Self.time(after: 40))
        _ = await launch.perform(.cleanUpAfterLaunch)

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.switchAborted))
        #expect(device.state?.switchedAt == nil)
        #expect(previousNames.count == 3)
        #expect(try backupNames(on: device) == previousNames)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證從切換與停止寫回之中較晚的時間起算，剛好滿 30 天就清理；裝置時間倒退時保留
    ///
    /// - Parameters:
    ///   - stoppedDay: 停止寫回的那一天，從切換算起；`nil` 代表沒有退役的紀錄
    ///   - currentDay: 現在是哪一天，從切換算起
    ///   - isRemoved: 預期是否清理
    /// - Throws: 建立或刪除目錄失敗時丟出錯誤
    @Test(
        arguments: [
            (nil, 29.99, false),
            (nil, 30, true),
            (20, 49.99, false),
            (20, 50, true),
            (0, -1, false),
        ] as [(Double?, Double, Bool)]
    )
    func removeExpiredBackups_切換與停止寫回的時間_從較晚的起算(
        stoppedDay: Double?,
        currentDay: Double,
        isRemoved: Bool
    ) throws {
        // Given
        let device = try MigrationTestDevice()
        try writePreviousBackups(on: device)
        let currentTime = Self.time(after: currentDay)
        let retention = ColdBackupRetention(
            backup: MigrationColdBackup(
                storeURL: device.locations.rootDirectory.appending(path: "BuyLedger.store"),
                directory: device.locations.backupsDirectory,
                now: { currentTime }
            ),
            now: { currentTime }
        )
        let state = MigrationState(
            primaryStore: .shared,
            writerBuild: MigrationTestDevice.appVersion,
            hasUnlandedSharedData: true,
            switchedAt: EpochMilliseconds(Self.time(after: 0)),
            retirement: stoppedDay.map { day in
                let stoppedAt = EpochMilliseconds(Self.time(after: day))
                return LegacyStoreRetirement(stoppedAt: stoppedAt, dataThrough: stoppedAt)
            }
        )

        // When
        retention.removeExpiredBackups(state: state)

        // Then
        let expectedNames = isRemoved ? [] : Self.previousBackupNames
        #expect(try backupNames(on: device) == expectedNames)
        try device.remove()
    }
}

// MARK: - Private Method

private extension ColdBackupRetentionTests {

    /// 切換並停止寫回之後經過幾天的時間
    ///
    /// - Parameter days: 經過的天數
    /// - Returns: 那時的時間
    static func time(after days: Double) -> Date {
        MigrationTestDevice.switchTime.addingTimeInterval(days * 86_400)
    }

    /// 列出裝置上的全部冷備份
    ///
    /// - Parameter device: 要列出的裝置
    /// - Returns: 依字母順序排列的目錄名
    /// - Throws: 讀取目錄失敗時丟出錯誤
    func backupNames(on device: MigrationTestDevice) throws -> [String] {
        try device.entryNames(in: device.locations.backupsDirectory)
    }

    /// 建立已經切換並退役，還留著三份冷備份的裝置
    ///
    /// - Returns: 有一筆訂單的裝置
    /// - Throws: 建立裝置、匯入、切換或寫檔失敗時丟出錯誤
    func makeSwitchedDevice() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try await device.switchToSharedLedger()
        try writePreviousBackups(on: device)
        return device
    }

    /// 留下之前的版本寫出的兩份冷備份
    ///
    /// - Parameter device: 要寫入的裝置
    /// - Throws: 建立目錄或寫檔失敗時丟出錯誤
    func writePreviousBackups(on device: MigrationTestDevice) throws {
        for name in Self.previousBackupNames {
            let directory = device.locations.backupsDirectory.appending(path: name)
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            try Data("backup".utf8).write(to: directory.appending(path: "BuyLedger.store"))
        }
    }
}
