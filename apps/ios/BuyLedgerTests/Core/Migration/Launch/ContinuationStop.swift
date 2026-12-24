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

    /// 建立新的共用資料庫之後
    case ledgerCreated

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

        // MARK: - Init

        /// 以預期的內容建立
        ///
        /// - Parameters:
        ///   - primaryStore: 狀態檔記錄的主要來源
        ///   - isMoveAsidePending: 狀態檔是否記著還沒做完的移開
        ///   - movedAsideCount: 移開保留的共用資料庫有幾份
        init(primaryStore: MigrationPrimaryStore?, isMoveAsidePending: Bool, movedAsideCount: Int) {
            self.primaryStore = primaryStore
            self.isMoveAsidePending = isMoveAsidePending
            self.movedAsideCount = movedAsideCount
        }

        /// 讀出裝置上的進度
        ///
        /// - Parameter device: 已經終止的裝置
        /// - Throws: 讀取目錄失敗時丟出錯誤
        init(_ device: MigrationTestDevice) throws {
            primaryStore = device.state?.primaryStore
            isMoveAsidePending = device.state?.pendingMoveAsideDirectoryName != nil
            movedAsideCount = try device.movedAsideDirectoryNames().count
        }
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

        case .ledgerCreated, .partlyImported:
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
    ///   - buildPrimaryStore: 這個版本要以哪一個資料庫為主
    /// - Throws: 改變權限、讀寫任何一個資料庫失敗時丟出錯誤
    func interruptContinuation(
        on device: MigrationTestDevice,
        reason: LaunchBlockReason,
        build buildPrimaryStore: MigrationPrimaryStore = .swiftData
    ) async throws {
        let launch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                buildPrimaryStore: buildPrimaryStore
            )
        )
        switch self {
        case .backupWritten:
            let root = device.locations.rootDirectory
            try MigrationStateStoreTestSupport.setPermissions(0o555, at: root)
            _ = await launch.perform(.resolveBlock(.continueWithLegacyStore, reason: reason))
            try MigrationStateStoreTestSupport.setPermissions(0o755, at: root)

        case .stateRewritten:
            await recordContinuation(in: launch)

        case .directoryMoved:
            await recordContinuation(in: launch)
            let directoryName = try #require(device.state?.pendingMoveAsideDirectoryName)
            #expect(await launch.operations.ledger.moveAside(to: directoryName))

        case .ledgerCreated:
            await recordContinuation(in: launch)
            #expect(await launch.operations.preparer.moveAside()?.isOpen == true)

        case .partlyImported:
            await recordContinuation(in: launch)
            _ = await launch.operations.preparer.moveAside()
            try device.rejectSharedMeta("importCompletedAt")
            _ = await launch.operations.importer.run()
        }
        try await launch.terminate()
        if self == .partlyImported {
            try device.acceptSharedMeta("importCompletedAt")
        }
    }
}

// MARK: - Private Method

private extension ContinuationStop {

    /// 寫好冷備份與狀態檔，還不移開共用資料庫
    ///
    /// - Parameter launch: 顯示阻擋畫面的啟動
    func recordContinuation(in launch: MigrationTestLaunch) async {
        let status = await launch.operations.ledger.status()
        #expect(launch.operations.launch.continuation.record(status: status) == .recorded)
    }
}
