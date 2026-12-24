//
//  ContinuationStop.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 使用者選擇以舊資料繼續之後，App 在哪一步之後終止
enum ContinuationStop: CaseIterable, Sendable {

    /// 冷備份寫好之後
    case backupWritten

    /// 狀態檔改回以 SwiftData 為主之後
    case stateRewritten

    /// 共用資料庫的目錄移開之後
    case directoryMoved

    /// 重新匯入到一半，還沒記下完成
    case partlyImported
}

// MARK: - Nested Types

extension ContinuationStop {

    /// 終止之後留在裝置上的進度，用來確認真的停在指定的位置
    struct Progress: Equatable {

        /// 狀態檔記錄的主要來源
        let primaryStore: MigrationPrimaryStore?

        /// 狀態檔是否記著還沒做完的移開
        let isMoveAsidePending: Bool

        /// 移開保留的共用資料庫有幾份
        let movedAsideCount: Int
    }
}

// MARK: - Computed Properties

extension ContinuationStop {

    /// 終止之後預期留下的進度
    var expectedProgress: Progress {
        switch self {
        case .backupWritten:
            Progress(primaryStore: .shared, isMoveAsidePending: false, movedAsideCount: 0)

        case .stateRewritten:
            Progress(primaryStore: .swiftData, isMoveAsidePending: true, movedAsideCount: 0)

        case .directoryMoved:
            Progress(primaryStore: .swiftData, isMoveAsidePending: true, movedAsideCount: 1)

        case .partlyImported:
            Progress(primaryStore: .swiftData, isMoveAsidePending: false, movedAsideCount: 1)
        }
    }
}

// MARK: - Internal Method

extension ContinuationStop {

    /// 啟動、選擇以舊資料繼續，並在這一步之後結束這次啟動
    ///
    /// - Parameters:
    ///   - device: 顯示阻擋畫面的裝置
    ///   - reason: 畫面顯示的原因
    /// - Throws: 改變權限、讀寫任何一個資料庫失敗時丟出錯誤
    func interruptContinuation(
        on device: MigrationTestDevice,
        reason: LaunchBlockReason
    ) async throws {
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let root = device.locations.rootDirectory
        let request = MigrationRequest.resolveBlock(.continueWithLegacyStore, reason: reason)
        switch self {
        case .backupWritten:
            try MigrationStateStoreTestSupport.setPermissions(0o555, at: root)
            _ = await launch.perform(request)
            try MigrationStateStoreTestSupport.setPermissions(0o755, at: root)
            try await launch.terminate()

        case .stateRewritten:
            let status = try await launch.sharedStatus()
            #expect(launch.operations.launch.continuation.record(status: status) == .recorded)
            try await launch.terminate()

        case .directoryMoved:
            let status = try await launch.sharedStatus()
            #expect(launch.operations.launch.continuation.record(status: status) == .recorded)
            let directoryName = try #require(device.state?.pendingMoveAsideDirectoryName)
            #expect(await launch.operations.ledger.moveAside(to: directoryName))
            try await launch.terminate()

        case .partlyImported:
            _ = await launch.perform(request)
            try device.rejectSharedMeta("importCompletedAt")
            _ = await launch.perform(.importLegacyStore)
            try await launch.terminate()
            try device.acceptSharedMeta("importCompletedAt")
        }
    }
}
