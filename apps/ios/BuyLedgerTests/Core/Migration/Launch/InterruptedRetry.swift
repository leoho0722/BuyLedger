//
//  InterruptedRetry.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

/// 連續中斷三次之後使用者重試、途中又終止的情況
enum InterruptedRetry: CaseIterable, Sendable {

    /// 已經以共用資料庫為主，重試會開啟它
    case sharedPrimary

    /// 沒有狀態檔，重試會開啟一次共用資料庫
    case missingStateFile

    /// 以 SwiftData 為主而且有訂單，重試不開啟舊檔就移開共用資料庫
    case legacyPrimary
}

// MARK: - Computed Properties

extension InterruptedRetry {

    /// 這個情況的阻擋畫面顯示的原因
    var blockReason: LaunchBlockReason {
        switch self {
        case .sharedPrimary:
            .sharedUnavailable(.repeatedInterruptions)

        case .missingStateFile:
            .stateFileUnavailable

        case .legacyPrimary:
            .switchAborted(.repeatedInterruptions)
        }
    }
}

// MARK: - Internal Method

extension InterruptedRetry {

    /// 把裝置準備成這個情況，還沒有任何沒做完的啟動
    ///
    /// - Parameter device: 要準備的裝置，SwiftData 至少有一筆訂單
    /// - Throws: 匯入、切換或刪除狀態檔失敗時丟出錯誤
    func prepare(_ device: MigrationTestDevice) async throws {
        switch self {
        case .sharedPrimary:
            try await device.switchToSharedStore()

        case .missingStateFile:
            try await device.switchToSharedStore()
            try FileManager.default.removeItem(
                at: MigrationStateStoreTestSupport.stateFileURL(
                    in: device.locations.rootDirectory
                )
            )

        case .legacyPrimary:
            try await device.launchAfterImport().terminate()
        }
    }
}
