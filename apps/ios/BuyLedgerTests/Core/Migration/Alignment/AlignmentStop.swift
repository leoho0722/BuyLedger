//
//  AlignmentStop.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

@testable import BuyLedger

/// 切換後的對齊在哪一步停下，依執行的順序
enum AlignmentStop: CaseIterable, Sendable {

    /// 讀不出 SwiftData
    case legacyStoreUnreadable

    /// 差異記不進共用資料庫
    case comparisonNotRecorded

    /// 記下冷備份的目錄名之後，空間放不下備份
    case insufficientSpace

    /// 記下冷備份的目錄名之後，寫不出備份
    case backupNotWritten

    /// 冷備份寫好之後，改不動 SwiftData
    case notWritten

    /// SwiftData 只更新了一部分
    case partlyWritten
}

// MARK: - Nested Types

extension AlignmentStop {

    /// 停下之後留在裝置上的進度，用來確認真的停在指定的位置
    struct Progress: Equatable {

        /// 共用資料庫是否記下冷備份的目錄名
        let hasPlannedBackup: Bool

        /// 冷備份是否寫好
        let hasBackup: Bool

        /// SwiftData 是否已經改變
        let hasChangedLegacyStore: Bool
    }
}

// MARK: - Computed Properties

extension AlignmentStop {

    /// 停下之後預期留下的進度
    var expectedProgress: Progress {
        switch self {
        case .legacyStoreUnreadable, .comparisonNotRecorded:
            Progress(hasPlannedBackup: false, hasBackup: false, hasChangedLegacyStore: false)

        case .insufficientSpace, .backupNotWritten:
            Progress(hasPlannedBackup: true, hasBackup: false, hasChangedLegacyStore: false)

        case .notWritten:
            Progress(hasPlannedBackup: true, hasBackup: true, hasChangedLegacyStore: false)

        case .partlyWritten:
            Progress(hasPlannedBackup: true, hasBackup: true, hasChangedLegacyStore: true)
        }
    }

    /// 停下之後狀態頁顯示的原因
    var expectedReason: MigrationAttentionReason {
        switch self {
        case .legacyStoreUnreadable:
            .writeBackUnavailable

        case .comparisonNotRecorded:
            .sharedDatabaseUnreadable

        case .insufficientSpace:
            .insufficientSpace

        case .backupNotWritten, .notWritten, .partlyWritten:
            .alignmentFailed
        }
    }
}

// MARK: - Internal Method

extension AlignmentStop {

    /// 啟動並比對，讓對齊停在這一步，再結束這次啟動；留在裝置上的進度和當下終止相同
    ///
    /// - Parameters:
    ///   - device: 以共用資料庫為主，而且兩邊的資料不同的裝置
    ///   - inspect: 結束之前檢查這次啟動
    /// - Throws: 改變權限、讀寫任何一個資料庫失敗時丟出錯誤
    func interruptAlignment(
        on device: MigrationTestDevice,
        inspecting inspect: (MigrationTestLaunch) async throws -> Void = { _ in }
    ) async throws {
        try obstruct(device)
        let launch = await device.launchSharedBuildNextDay(
            availableCapacity: self == .insufficientSpace ? 1_000 : 1_000_000_000,
            database: makeDatabase(on: device)
        )
        _ = await launch.perform(.compareStoresDaily)
        try await inspect(launch)
        try await launch.terminate()
        try removeObstruction(from: device)
    }
}

// MARK: - Private Method

private extension AlignmentStop {

    /// 建立讀寫到指定次數就失敗的 SwiftData 資料庫
    ///
    /// - Parameter device: 執行的裝置
    /// - Returns: 不需要失敗時直接使用裝置上的資料庫
    func makeDatabase(on device: MigrationTestDevice) -> any BuyLedgerDatabaseProtocol {
        let database = device.makeDatabase()
        return switch self {
        case .legacyStoreUnreadable:
            LegacyDatabaseSpy(database, failingFromRead: 1)

        case .notWritten:
            OrderWriteRecordingDatabase(database, failingWrite: 1)

        case .partlyWritten:
            // 第一次寫入更新訂單的欄位，第二次才寫照片
            OrderWriteRecordingDatabase(database, failingWrite: 2)

        case .comparisonNotRecorded, .insufficientSpace, .backupNotWritten:
            database
        }
    }

    /// 讓下一步寫不進去
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 改變權限或寫入共用資料庫失敗時丟出錯誤
    func obstruct(_ device: MigrationTestDevice) throws {
        switch self {
        case .comparisonNotRecorded:
            try device.rejectSharedMeta("alignmentBackupName")

        case .backupNotWritten:
            try MigrationStateStoreTestSupport.setPermissions(
                0o555,
                at: device.locations.backupsDirectory
            )

        case .legacyStoreUnreadable, .insufficientSpace, .notWritten, .partlyWritten:
            break
        }
    }

    /// 恢復成可以寫入
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 改變權限或寫入共用資料庫失敗時丟出錯誤
    func removeObstruction(from device: MigrationTestDevice) throws {
        switch self {
        case .comparisonNotRecorded:
            try device.acceptSharedMeta("alignmentBackupName")

        case .backupNotWritten:
            try MigrationStateStoreTestSupport.setPermissions(
                0o755,
                at: device.locations.backupsDirectory
            )

        case .legacyStoreUnreadable, .insufficientSpace, .notWritten, .partlyWritten:
            break
        }
    }
}
