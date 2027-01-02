//
//  MoveAsideStop.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// 使用者確認移開共用資料庫之後，App 在哪一步之後終止
enum MoveAsideStop: CaseIterable, Sendable {

    /// 狀態檔記下要移開之後，目錄還沒移開
    case stateRewritten

    /// 目錄移開之後，還沒建立新的共用資料庫
    case directoryMoved

    /// 建立新的共用資料庫之後，狀態檔還沒記下移開完成
    case ledgerCreated

    /// 狀態檔記下移開完成之後
    case finished
}

// MARK: - Nested Types

extension MoveAsideStop {

    /// 終止之後留在裝置上的進度，用來確認真的停在指定的位置
    struct Progress: Equatable {

        /// 狀態檔記錄的主要來源
        let primaryStore: MigrationPrimaryStore?

        /// 狀態檔是否記著還沒做完的移開
        let isMoveAsidePending: Bool

        /// 移開保留的共用資料庫有幾份
        let movedAsideCount: Int

        /// 原本的位置是否有共用資料庫的檔案
        let hasDatabase: Bool
    }
}

// MARK: - Init

extension MoveAsideStop.Progress {

    /// 讀出裝置上的進度；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter device: 已經終止的裝置
    /// - Throws: 讀取目錄失敗時丟出錯誤
    init(_ device: MigrationTestDevice) throws {
        self.init(
            primaryStore: device.state?.primaryStore,
            isMoveAsidePending: device.state?.pendingMoveAsideDirectoryName != nil,
            movedAsideCount: try device.movedAsideDirectoryNames().count,
            hasDatabase: FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path)
        )
    }
}

// MARK: - Computed Properties

extension MoveAsideStop {

    /// 終止之後預期留下的進度
    var expectedProgress: Progress {
        Progress(
            primaryStore: .swiftData,
            isMoveAsidePending: self != .finished,
            movedAsideCount: self == .stateRewritten ? 0 : 1,
            hasDatabase: self != .directoryMoved
        )
    }
}

// MARK: - Internal Method

extension MoveAsideStop {

    /// 隔天啟動、確認移開共用資料庫，並在這一步之後結束這次啟動
    ///
    /// - Parameter device: 已經以共用資料庫為主、會顯示阻擋畫面的裝置
    /// - Throws: 狀態檔沒有寫入時由 `#require` 丟出，移動目錄或關閉資料庫失敗時丟出錯誤
    func interruptMove(on device: MigrationTestDevice) async throws {
        let launch = await device.launchNextDay()
        let operations = launch.operations
        let directoryName = try #require(
            operations.preparer.recordMoveAside(isConfirmed: true)
        )
        switch self {
        case .stateRewritten, .directoryMoved:
            break

        case .ledgerCreated:
            #expect(
                await operations.ledger.moveAside(
                    to: directoryName,
                    retirement: operations.preparer.validRetirement
                )
            )

        case .finished:
            #expect(await operations.preparer.moveAside()?.status != nil)
        }
        try await launch.terminate()
        if self == .directoryMoved {
            try FileManager.default.moveItem(
                at: device.locations.sharedDatabaseDirectory,
                to: device.locations.rootDirectory.appending(path: directoryName)
            )
        }
    }
}
