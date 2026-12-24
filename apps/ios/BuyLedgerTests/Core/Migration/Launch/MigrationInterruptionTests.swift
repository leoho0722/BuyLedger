//
//  MigrationInterruptionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 在每兩步之間終止後以同一組檔案重新啟動的單元測試，使用真正的兩個資料庫與狀態檔
struct MigrationInterruptionTests {

    // MARK: - Properties

    /// 兩邊都有、共用資料庫的檔案遺失的照片
    private let sharedPhoto = Data([1, 2, 3])

    /// 改用共用資料庫之前的照片
    private let oldPhoto = Data([4, 5, 6])

    /// 改用共用資料庫之後的照片
    private let newPhoto = Data([7, 8, 9])

    /// 落地前後保留的冷備份
    private let backupName = "landing-20261225T093015123Z"

    // spectra-scenario: shadow-dual-write / The landing is interrupted
    // spectra-scenario: shadow-dual-write / The landing is interrupted after the state was written
    /// 驗證寫回途中不論在哪一步終止，下次啟動都得到相同的結果，冷備份是寫回之前的內容
    ///
    /// - Parameter stop: 在哪一步之後終止
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: LandingStop.allCases)
    func perform_寫回途中終止_下次啟動得到相同的結果(stop: LandingStop) async throws {
        // Given
        let device = try await makeDeviceWithNewerSharedData()
        try await stop.interruptLanding(on: device)
        let progress = LandingStop.Progress(
            hasBackup: try device.landingBackupNames() == [backupName],
            hasRestoredPhoto: device.hasSharedPhotoFile(of: sharedPhoto),
            primaryStore: device.state?.primaryStore,
            attemptCount: try device.sharedMeta("landingAttemptCount")
        )
        let relaunchTime = MigrationTestDevice.landingTime.addingTimeInterval(60)

        // When
        let launch = await device.launch(device.makeAssembly(at: relaunchTime))

        // Then
        let status = try await launch.sharedStatus()
        let landedAt = EpochMilliseconds(
            stop.expectedProgress.primaryStore == .swiftData
                ? MigrationTestDevice.landingTime
                : relaunchTime
        )
        #expect(progress == stop.expectedProgress)
        #expect(launch.status.gate == .ready)
        #expect(
            device.state == MigrationState(
                primaryStore: .swiftData,
                writerBuild: "2.7.0 (1)",
                hasUnlandedSharedData: false,
                switchedAt: EpochMilliseconds(
                    MigrationTestDevice.launchTime.addingTimeInterval(3_600)
                ),
                landedAt: landedAt
            )
        )
        #expect(
            try device.legacyPhotos()
                == ["A0001": [sharedPhoto], "A0002": [newPhoto], "A0004": []]
        )
        #expect(status.orderCount == 3)
        #expect(status.landedAt == landedAt)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        #expect(try device.sharedMeta("landingAttemptCount") == nil)
        #expect(try device.landingBackupNames() == [backupName])
        #expect(try device.backupPhotos(named: backupName) == photosBeforeLanding)
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Continuing is interrupted
    /// 驗證選擇以舊資料繼續之後不論在哪一步終止，SwiftData 都不變，最後匯入完成
    ///
    /// - Parameter stop: 在哪一步之後終止
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: ContinuationStop.allCases)
    func perform_以舊資料繼續途中終止_SwiftData不變並完成匯入(
        stop: ContinuationStop
    ) async throws {
        // Given
        let reason = LaunchBlockReason.landingFailed(.interrupted, attemptCount: 2)
        let device = try await makeDeviceWithNewerSharedData()
        try device.setSharedMeta("landingAttemptCount", to: "2")
        try device.setSharedMeta("landingBackupName", to: backupName)
        let checksum = try await device.legacyChecksum()
        try await stop.interruptContinuation(on: device, reason: reason)
        let progress = ContinuationStop.Progress(
            primaryStore: device.state?.primaryStore,
            isMoveAsidePending: device.state?.pendingMoveAsideDirectoryName != nil,
            movedAsideCount: try device.movedAsideDirectoryNames().count
        )
        let relaunchTime = MigrationTestDevice.landingTime.addingTimeInterval(60)

        // When
        let launch = await device.launch(device.makeAssembly(at: relaunchTime))
        let blockReason = launch.blockReason
        if blockReason != nil {
            _ = await launch.perform(.resolveBlock(.continueWithLegacyStore, reason: reason))
        }
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(progress == stop.expectedProgress)
        #expect(blockReason == (stop == .backupWritten ? reason : nil))
        #expect(launch.status.gate == .ready)
        #expect(mode == .imported)
        #expect(
            device.state == MigrationState(
                primaryStore: .swiftData,
                writerBuild: "2.7.0 (1)",
                hasUnlandedSharedData: false,
                switchedAt: EpochMilliseconds(
                    MigrationTestDevice.launchTime.addingTimeInterval(3_600)
                ),
                landedAt: EpochMilliseconds(
                    stop == .backupWritten ? relaunchTime : MigrationTestDevice.landingTime
                )
            )
        )
        #expect(try device.legacyPhotos() == photosBeforeLanding)
        #expect(try await launch.sharedStatus().orderCount == 3)
        #expect(try await device.legacyChecksum() == checksum)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try device.sharedMeta("landingAttemptCount") == nil)
        #expect(try device.landingBackupNames() == [backupName])
        #expect(try device.backupPhotos(named: backupName) == photosBeforeLanding)
        #expect(try device.movedAsideDirectoryNames().count == 1)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension MigrationInterruptionTests {

    /// 寫回之前 SwiftData 每筆訂單的照片
    var photosBeforeLanding: [String: [Data]] {
        ["A0001": [sharedPhoto], "A0002": [oldPhoto], "A0003": []]
    }

    /// 建立以共用資料庫為主的裝置：和 SwiftData 相比更新、刪除與新增各一筆訂單，也有一張照片檔遺失
    ///
    /// - Returns: 還沒寫回的裝置
    /// - Throws: 建立裝置或讀寫任何一個資料庫失敗時丟出錯誤
    func makeDeviceWithNewerSharedData() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(
            inserting: photosBeforeLanding.map { id, photos in
                MigrationTestDevice.makeOrderRecord(id: id, photos: photos)
            }
        )
        try await device.switchToSharedStore { orders in
            try await orders.saveOrderPersistingPhotos(.fixture(id: "A0002", photos: [newPhoto]))
            try await orders.removeOrder("A0003")
            try await orders.saveOrder(.fixture(id: "A0004"))
        }
        try device.removeSharedPhotoFile(of: sharedPhoto)
        return device
    }
}
