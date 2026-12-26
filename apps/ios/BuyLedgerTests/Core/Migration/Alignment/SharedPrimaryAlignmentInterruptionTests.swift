//
//  SharedPrimaryAlignmentInterruptionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 切換後寫回或對齊途中停下，再次啟動的單元測試，使用真正的兩個資料庫與狀態檔
struct SharedPrimaryAlignmentInterruptionTests {

    // MARK: - Properties

    /// 切換之前就有的照片
    private let photo = Data([1, 2, 3])

    /// 切換之後的照片
    private let newerPhoto = Data([4, 5, 6])

    /// 第一次對齊之前的冷備份
    private let backupName = "alignment-20261225T093015123Z"

    // spectra-scenario: primary-store-switch / The app is terminated before a write-back
    // spectra-scenario: shadow-dual-write / The app is terminated before a write is repeated
    /// 驗證存檔後還沒寫回就終止，下次啟動不等隔天的比對就對齊，並在讀完快照後就讓主內容出現；這次不同算漏寫，不算不符
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_寫回之前終止_下次啟動就對齊() async throws {
        // Given
        let device = try makeDevice(orderIDs: ["A0001"])
        try await device.terminateBeforeWriteBack { orders in
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "B0001", photos: [newerPhoto])
            )
        }
        let photosBeforeLaunch = try device.legacyPhotos()

        // When
        let launch = await device.launchSharedBuild(
            at: MigrationTestDevice.switchTime.addingTimeInterval(60)
        )

        // Then
        let firstReadyStatus = try #require(launch.statuses.first { $0.gate == .ready })
        let shadow = try await launch.sharedStatus().shadow
        #expect(photosBeforeLaunch == ["A0001": [photo]])
        #expect(launch.modes == [.notImported, .sharedPrimary, .comparing, .sharedPrimary])
        #expect(firstReadyStatus.mode == .comparing)
        #expect(shadow.queueLostCount == 1)
        #expect(shadow.mismatchCount == 0)
        #expect(try device.legacyPhotos() == ["A0001": [photo], "B0001": [newerPhoto]])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The alignment is interrupted
    /// 驗證對齊停在任何一步時都停止寫回，下次啟動做完，冷備份是第一次改動之前的內容，共用資料庫不變
    ///
    /// - Parameter stop: 停下的位置
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: AlignmentStop.allCases)
    func perform_對齊停在任何一步_下次啟動做完(stop: AlignmentStop) async throws {
        // Given
        let device = try await makeDeviceWithDifferences()
        let photosBeforeAlignment = try device.legacyPhotos()
        let checksum = try await device.legacyChecksum()
        try await stop.interruptAlignment(on: device) { launch in
            #expect(launch.status.mode == .needsAttention(stop.expectedReason))
            #expect(launch.operations.coordinator.permission == .primaryOnly)
        }
        let progress = AlignmentStop.Progress(
            hasPlannedBackup: try device.sharedMeta("alignmentBackupName") == backupName,
            hasBackup: try device.alignmentBackupNames() == [backupName],
            hasChangedLegacyStore: try await device.legacyChecksum() != checksum
        )

        // When
        let relaunchTime = MigrationTestDevice.landingTime.addingTimeInterval(60)
        let launch = await device.launchSharedBuild(at: relaunchTime)

        // Then
        let status = try await launch.sharedStatus()
        let backupNames = try device.alignmentBackupNames()
        #expect(progress == stop.expectedProgress)
        #expect(launch.status.mode == .sharedPrimary)
        #expect(
            try device.legacyPhotos()
                == ["A0001": [newerPhoto], "A0002": [photo], "B0001": [newerPhoto]]
        )
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(status.orderCount == 3)
        #expect(status.alignmentBackupName == nil)
        #expect(backupNames.count == 1)
        #expect(!progress.hasPlannedBackup || backupNames == [backupName])
        #expect(try device.backupPhotos(named: backupNames[0]) == photosBeforeAlignment)
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The alignment is interrupted
    /// 驗證一半的訂單寫入之後終止時，下次啟動只寫剩下的訂單
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_一半的訂單寫入後終止_下次啟動只寫剩下的() async throws {
        // Given
        let ids = (1...51).map { "A" + String($0 + 1_000) }
        let device = try makeDevice(orderIDs: ids)
        try await device.terminateBeforeWriteBack { orders in
            for id in ids {
                try await orders.upsertOrderPersistingPhotos(.fixture(id: id, photos: [newerPhoto]))
            }
        }
        // 第一次寫入更新訂單的欄位，之後每次最多寫 50 筆訂單的照片
        let interruptedLaunch = await device.launchSharedBuildNextDay(
            database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 3)
        )
        let updatedCount = try device.legacyPhotos().values.count { $0 == [newerPhoto] }
        let sharedChecksum = try await interruptedLaunch.sharedChecksum()
        try await interruptedLaunch.terminate()

        // When
        let recorder = OrderWriteRecordingDatabase(device.makeDatabase())
        let launch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(86_400),
            database: recorder
        )

        // Then
        #expect(updatedCount == 50)
        #expect(recorder.writes.flatMap(\.updatedOrderIDs) == ["A1051"])
        #expect(try device.alignmentBackupNames() == [backupName])
        #expect(try await launch.sharedChecksum() == sharedChecksum)
        #expect(try await device.legacyChecksum() == sharedChecksum)
        #expect(launch.status.mode == .sharedPrimary)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證中斷之前刪除的訂單，也算進完成時記下的筆數
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_刪除訂單之後中斷_完成時的筆數包含之前刪除的() async throws {
        // Given
        let device = try makeDevice(orderIDs: ["A0001", "A0007"])
        try await device.terminateBeforeWriteBack { orders in
            try await orders.removeOrder("A0007")
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0001", photos: [newerPhoto])
            )
        }
        let interruptedLaunch = await device.launchSharedBuildNextDay(
            database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 2)
        )
        let remainingIDs = try device.legacyPhotos().keys.sorted()
        try await interruptedLaunch.terminate()

        // When
        let launch = await device.launchSharedBuildNextDay()

        // Then
        let status = try await launch.sharedStatus()
        #expect(remainingIDs == ["A0001"])
        #expect(
            status.lastAlignment?.counts
                == ReverseAlignment.Counts(insertedCount: 0, updatedCount: 1, removedCount: 1)
        )
        #expect(
            status.issues.filter { $0.code == "alignmentRemoved" }
                .map { [$0.reference, $0.detail] } == [["A0007", backupName]]
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A landing of the previous build was interrupted
    /// 驗證前一個版本寫回到一半就終止時，再換回來的版本啟動就對齊，並移除沒有做完的落地紀錄
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_前一個版本落地到一半_啟動就對齊並移除落地紀錄() async throws {
        // Given
        let ids = (1...51).map { "A" + String($0 + 1_000) }
        let device = try makeDevice(orderIDs: ids)
        try await device.launchSharedBuild().terminate()
        let sharedLaunch = await device.launchSharedBuild(
            at: MigrationTestDevice.switchTime.addingTimeInterval(60)
        )
        for id in ids {
            try await sharedLaunch.makeOrderService(for: device.makeDatabase())
                .upsertOrderPersistingPhotos(.fixture(id: id, photos: [newerPhoto]))
        }
        await sharedLaunch.operations.coordinator.waitUntilIdle()
        try await sharedLaunch.terminate()
        // 前一個版本落地時，照片改回舊的內容，和只寫了一半相同
        for id in ids.prefix(25) {
            try device.replaceLegacyPhotos(ofOrder: id, with: [photo])
        }
        let landingLaunch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 1)
            )
        )
        let landing = try await landingLaunch.sharedStatus().landing
        let suspicion = landingLaunch.operations.coordinator.suspicion
        try await landingLaunch.terminate()

        // When
        let launch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(landing.isUnfinished)
        #expect(suspicion == nil)
        #expect(launch.modes == [.notImported, .sharedPrimary, .comparing, .sharedPrimary])
        #expect(status.landing == SharedLedgerStatus.Landing())
        #expect(status.lastAlignment?.counts == ReverseAlignment.Counts(updatedCount: 25))
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證對齊連續終止 App 五次後不再自動執行，使用者重新檢查才再做一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_對齊連續終止五次_重新檢查才再對齊() async throws {
        // Given
        let device = try await makeDeviceWithDifferences()
        let stateStore = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "2.8.0 (1)"
        )
        for _ in 1...5 {
            try stateStore.recordImportStart()
        }
        let checksum = try await device.legacyChecksum()
        let launch = await device.launchSharedBuildNextDay()
        let checksumAfterLaunch = try await device.legacyChecksum()

        // When
        let mode = await launch.perform(.recheck)

        // Then
        #expect(launch.preparedMode == .needsAttention(.repeatedInterruptions))
        #expect(checksumAfterLaunch == checksum)
        #expect(mode == .sharedPrimary)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension SharedPrimaryAlignmentInterruptionTests {

    /// 建立還沒切換的裝置，每筆訂單都有同一張照片
    ///
    /// - Parameter orderIDs: 訂單編號
    /// - Returns: 還沒切換的裝置
    /// - Throws: 建立裝置失敗時丟出錯誤
    func makeDevice(orderIDs: [String]) throws -> MigrationTestDevice {
        try MigrationTestDevice(
            inserting: orderIDs.map {
                MigrationTestDevice.makeOrderRecord(id: $0, photos: [photo])
            }
        )
    }

    /// 建立已經切換的裝置，共用資料庫多一筆訂單，並換掉一筆訂單的照片，都還沒寫回
    ///
    /// - Returns: 兩邊的資料不同的裝置
    /// - Throws: 建立裝置或寫入共用資料庫失敗時丟出錯誤
    func makeDeviceWithDifferences() async throws -> MigrationTestDevice {
        let device = try makeDevice(orderIDs: ["A0001", "A0002"])
        let launch = await device.launchSharedBuild()
        // 不經過寫入協調，兩邊不同而沒有留下疑點，由每日比對發現
        let orders = SharedOrderTestAccess(
            environment: launch.operations.ledger.environment,
            makeUUID: { UUID() }
        ).service
        try await orders.upsertOrderPersistingPhotos(.fixture(id: "A0001", photos: [newerPhoto]))
        try await orders.upsertOrderPersistingPhotos(.fixture(id: "B0001", photos: [newerPhoto]))
        try await launch.terminate()
        return device
    }
}
