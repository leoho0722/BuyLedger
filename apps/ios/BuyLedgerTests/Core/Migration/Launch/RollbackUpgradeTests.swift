//
//  RollbackUpgradeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 退役之後換回之前的版本再升級的單元測試，每次啟動都使用真正的兩個資料庫、照片檔與狀態檔
struct RollbackUpgradeTests {

    // spectra-scenario: primary-store-switch / Upgrading again after a rollback
    /// 驗證換回 2.7.0 並新增訂單後再次升級會重新匯入並切換，訂單與照片都在共用資料庫，SwiftData 重新退役
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_退役後換回並新增訂單再升級_重新切換並退役() async throws {
        // Given
        let importedPhoto = Data([1, 2, 3])
        let newerPhoto = Data([4, 5, 6])
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [importedPhoto])]
        )
        try await device.switchToSharedLedger()
        let previousRetirement = try #require(device.state?.retirement)
        try device.rollBackToLegacyStore()
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "B0001", photos: [newerPhoto])])
        let upgradeTime = MigrationTestDevice.nextDayTime.addingTimeInterval(3_600)

        // When
        let launch = await device.launch(at: upgradeTime)

        // Then
        let landedAt = EpochMilliseconds(MigrationTestDevice.nextDayTime)
        let upgradedAt = EpochMilliseconds(upgradeTime)
        let retirement = LegacyStoreRetirement(stoppedAt: upgradedAt, dataThrough: upgradedAt)
        #expect(previousRetirement.retiredAt < landedAt)
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.switchSummaries.map(\.outcomeCode) == ["switched", "switched"])
        #expect(device.state?.switchedAt == upgradedAt)
        #expect(device.state?.retirement == retirement)
        #expect(try await launch.sharedStatus().retirement == retirement)
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == ["A0001", "B0001"])
        #expect(try await launch.orders.fetchOrderPhotos("A0001") == [importedPhoto])
        #expect(try await launch.orders.fetchOrderPhotos("B0001") == [newerPhoto])
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Upgrading again after a build that writes back
    /// 驗證退役之後裝回仍會寫回的版本，它對齊兩邊並新增訂單，再升級時重新記下停止寫回、退役與資料日期；
    /// 對齊之前的冷備份從這次停止寫回起重新計算保留的天數
    ///
    /// - Parameter isBehind: 裝回的版本最後新增的訂單是否還沒寫回 SwiftData
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_退役後裝回會寫回的版本再升級_重新記下退役(isBehind: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger()
        let previousRetirement = try #require(device.state?.retirement)
        // 超過第一次退役之後保留冷備份的天數
        let alignmentTime = MigrationTestDevice.switchTime.addingTimeInterval(40 * 86_400)
        let backupName = try await resumeWriteBack(
            on: device,
            at: alignmentTime,
            isBehind: isBehind
        )
        let upgradeTime = alignmentTime.addingTimeInterval(3_600)

        // When
        let launch = await device.launch(at: upgradeTime)
        _ = await launch.perform(.cleanUpAfterLaunch)

        // Then
        let retirement = LegacyStoreRetirement(
            stoppedAt: EpochMilliseconds(upgradeTime),
            dataThrough: EpochMilliseconds(isBehind ? alignmentTime : upgradeTime)
        )
        let issues: [MigrationIssue] = isBehind
            ? [
                MigrationIssue(
                    .legacyStoreBehind,
                    detail: LegacyStoreLag.writeBackBehind.rawValue
                ),
            ]
            : []
        let status = try await launch.sharedStatus()
        #expect(previousRetirement.retiredAt == EpochMilliseconds(MigrationTestDevice.switchTime))
        #expect(launch.gates == [.checking, .ready])
        #expect(device.state?.switchedAt == previousRetirement.retiredAt)
        #expect(device.state?.retirement == retirement)
        #expect(status.retirement == retirement)
        #expect(status.issues == issues)
        #expect(try device.backupNames(withPrefix: "alignment-") == [backupName])
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == ["A0001", "B0001"])
        #expect(device.summaries.count == 1)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()

        let stateFileData = device.stateFileData
        let nextLaunch = await device.launch(at: upgradeTime.addingTimeInterval(60))
        #expect(nextLaunch.gates == [.checking, .ready])
        #expect(device.stateFileData == stateFileData)
        #expect(try await nextLaunch.sharedStatus().issues == issues)
        try await nextLaunch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension RollbackUpgradeTests {

    /// 留下裝回仍會寫回的版本之後的紀錄：備份並對齊兩邊，再新增一筆訂單
    ///
    /// - Parameters:
    ///   - device: 已經退役、沒有啟動中的裝置
    ///   - time: 對齊的時間
    ///   - isBehind: 新增的訂單是否還沒寫回 SwiftData
    /// - Returns: 對齊之前的冷備份名稱
    /// - Throws: 讀寫任何一個資料庫或檔案失敗時丟出錯誤
    func resumeWriteBack(
        on device: MigrationTestDevice,
        at time: Date,
        isBehind: Bool
    ) async throws -> String {
        let launch = await device.launch(at: time)
        try await launch.orders.putOrder(.fixture(id: "B0001"))
        try await launch.terminate()
        if !isBehind {
            try device.insert([MigrationTestDevice.makeOrderRecord(id: "B0001")])
        }
        let sequences = MigrationSequences(writeIntent: 9, secondaryApplied: isBehind ? 8 : 9)
        try WriteBackLeftover(sequences: sequences, lastMatchedAt: time, keepsRetirement: true)
            .apply(to: device)
        try device.setSharedMeta("alignmentLastAt", to: String(EpochMilliseconds(time).value))

        let backupName = "alignment-\(time.formatted(.compactUTCTimestamp))"
        let backupDirectory = device.locations.backupsDirectory.appending(path: backupName)
        try FileManager.default.createDirectory(
            at: backupDirectory,
            withIntermediateDirectories: true
        )
        try Data("backup".utf8).write(to: backupDirectory.appending(path: "BuyLedger.store"))
        return backupName
    }
}
