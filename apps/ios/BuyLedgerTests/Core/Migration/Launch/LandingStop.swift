//
//  LandingStop.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

@testable import BuyLedger

/// 把共用資料庫的資料寫回 SwiftData 途中，App 在哪一步之後終止
enum LandingStop: CaseIterable, Sendable {

    /// 記下次數與冷備份的目錄名之後
    case attemptRecorded

    /// 冷備份寫好之後
    case backupWritten

    /// 補回照片檔之後
    case photosRestored

    /// SwiftData 更新到一半
    case partlyAligned

    /// 確認兩邊相同之後
    case verified

    /// 狀態檔改回以 SwiftData 為主之後
    case stateRewritten

    /// 全部做完之後
    case finished
}

// MARK: - Nested Types

extension LandingStop {

    /// 終止之後留在裝置上的進度，用來確認真的停在指定的位置
    struct Progress: Equatable {

        /// 冷備份是否寫好
        let hasBackup: Bool

        /// 遺失的照片檔是否補回
        let hasRestoredPhoto: Bool

        /// 狀態檔記錄的主要來源
        let primaryStore: MigrationPrimaryStore?

        /// 共用資料庫記錄的次數
        let attemptCount: String?
    }
}

// MARK: - Computed Properties

extension LandingStop {

    /// 終止之後預期留下的進度
    var expectedProgress: Progress {
        switch self {
        case .attemptRecorded:
            Progress(
                hasBackup: false,
                hasRestoredPhoto: false,
                primaryStore: .shared,
                attemptCount: "1"
            )

        case .backupWritten:
            Progress(
                hasBackup: true,
                hasRestoredPhoto: false,
                primaryStore: .shared,
                attemptCount: "1"
            )

        case .photosRestored, .partlyAligned, .verified:
            Progress(
                hasBackup: true,
                hasRestoredPhoto: true,
                primaryStore: .shared,
                attemptCount: "1"
            )

        case .stateRewritten:
            Progress(
                hasBackup: true,
                hasRestoredPhoto: true,
                primaryStore: .swiftData,
                attemptCount: "1"
            )

        case .finished:
            Progress(
                hasBackup: true,
                hasRestoredPhoto: true,
                primaryStore: .swiftData,
                attemptCount: nil
            )
        }
    }
}

// MARK: - Internal Method

extension LandingStop {

    /// 啟動並在這一步之後讓下一步失敗，再結束這次啟動；效果和當下終止相同
    ///
    /// - Parameter device: 以共用資料庫為主的裝置
    /// - Throws: 改變權限、讀寫任何一個資料庫失敗時丟出錯誤
    func interruptLanding(on device: MigrationTestDevice) async throws {
        try obstruct(device)
        let launch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                database: makeDatabase(on: device)
            )
        )
        try await launch.terminate()
        try removeObstruction(from: device)
    }
}

// MARK: - Private Method

private extension LandingStop {

    /// 建立讀寫到指定次數就失敗的 SwiftData 資料庫
    ///
    /// - Parameter device: 執行的裝置
    /// - Returns: 不需要失敗時直接使用裝置上的資料庫
    func makeDatabase(on device: MigrationTestDevice) -> any BuyLedgerDatabaseProtocol {
        let database = device.makeDatabase()
        return switch self {
        case .backupWritten:
            LegacyDatabaseSpy(database, failingFromRead: 1)

        case .photosRestored:
            // 前兩次讀取用來找出遺失的照片
            LegacyDatabaseSpy(database, failingFromRead: 3)

        case .partlyAligned:
            // 第一次寫入更新訂單的欄位，第二次才寫照片
            OrderWriteRecordingDatabase(database, failingWrite: 2)

        case .attemptRecorded, .verified, .stateRewritten, .finished:
            database
        }
    }

    /// 讓下一步寫不進去
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 改變權限或寫入共用資料庫失敗時丟出錯誤
    func obstruct(_ device: MigrationTestDevice) throws {
        switch self {
        case .attemptRecorded:
            try MigrationStateStoreTestSupport.setPermissions(
                0o555,
                at: device.locations.backupsDirectory
            )

        case .verified:
            try MigrationStateStoreTestSupport.setPermissions(
                0o555,
                at: device.locations.rootDirectory
            )

        case .stateRewritten:
            try device.rejectSharedMeta("landedAt")

        case .backupWritten, .photosRestored, .partlyAligned, .finished:
            break
        }
    }

    /// 恢復成可以寫入
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 改變權限或寫入共用資料庫失敗時丟出錯誤
    func removeObstruction(from device: MigrationTestDevice) throws {
        switch self {
        case .attemptRecorded:
            try MigrationStateStoreTestSupport.setPermissions(
                0o755,
                at: device.locations.backupsDirectory
            )

        case .verified:
            try MigrationStateStoreTestSupport.setPermissions(
                0o755,
                at: device.locations.rootDirectory
            )

        case .stateRewritten:
            try device.acceptSharedMeta("landedAt")

        case .backupWritten, .photosRestored, .partlyAligned, .finished:
            break
        }
    }
}
