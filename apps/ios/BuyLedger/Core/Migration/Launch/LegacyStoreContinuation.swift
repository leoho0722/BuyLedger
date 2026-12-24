//
//  LegacyStoreContinuation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import OSLog

/// 使用者選擇以 SwiftData 現有的資料繼續：先備份，再記下要改回以 SwiftData 為主並移開共用資料庫
struct LegacyStoreContinuation: Sendable {

    // MARK: - Properties

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 開啟與移開共用資料庫的方式
    let preparer: LedgerPreparer

    /// 改變主要來源之前的冷備份
    let backup: LandingBackup

    /// 取得目前時間
    let now: @Sendable () -> Date
}

// MARK: - Nested Types

extension LegacyStoreContinuation {

    /// 記下選擇的結果
    enum Outcome: Equatable, Sendable {

        /// 已經記進狀態檔，接著移開共用資料庫
        case recorded

        /// 空間不夠寫冷備份，沒有改變任何資料
        ///
        /// - Parameter requiredByteCount: 需要的位元組數
        case insufficientSpace(requiredByteCount: Int64)

        /// 備份或寫檔失敗，沒有改變任何資料
        case failed
    }
}

// MARK: - Internal Method

extension LegacyStoreContinuation {

    /// 寫好冷備份，並在一次寫檔內改回以 SwiftData 為主、記下時間與要移開的目錄名
    ///
    /// - Parameter status: 共用資料庫的遷移狀態，沒有開啟或讀不到時為 `nil`
    /// - Returns: 是否已經記下
    func record(status: SharedLedgerStatus?) -> Outcome {
        let recordedName = status?.landing.backupName
        if case .insufficientSpace(let byteCount) = backup.insufficientSpaceReason(
            reusing: recordedName
        ) {
            return .insufficientSpace(requiredByteCount: byteCount)
        }
        guard backup.prepare(named: recordedName ?? backup.makeName()) else {
            return .failed
        }

        do throws(MigrationStateError) {
            try recordState(status: status)
            return .recorded
        } catch {
            AppLogger.persistence.error("沒有改回以 SwiftData 為主：\(String(describing: error))")
            return .failed
        }
    }
}

// MARK: - Private Method

private extension LegacyStoreContinuation {

    /// 改寫狀態檔；原本的檔案不能用時先改名保留
    ///
    /// - Parameter status: 共用資料庫的遷移狀態，沒有開啟或讀不到時為 `nil`
    /// - Throws: 寫檔失敗時丟出 `MigrationStateError`
    func recordState(status: SharedLedgerStatus?) throws(MigrationStateError) {
        let directoryName = preparer.makeMovedAsideDirectoryName()
        var switchTimes = [status?.switchedAt]
        if case .established(let state) = stateStore.access {
            switchTimes.append(state.switchedAt)
        }
        // 要晚於改用共用資料庫的時間，移開後的新資料庫才可以清空重建
        let landedAt = switchTimes.compactMap(\.self)
            .map { EpochMilliseconds($0.value + 1) }
            .reduce(EpochMilliseconds(now()), max)

        if case .established = stateStore.access {
            try stateStore.beginMoveAside(to: directoryName, landedAt: landedAt)
        } else {
            let timestamp = now().formatted(.compactUTCTimestamp)
            try stateStore.replaceUnusableState(
                movingAsideTo: directoryName,
                landedAt: landedAt,
                retainingFileAs: "BuyLedger-migration-state-unreadable-\(timestamp).json"
            )
        }
    }
}
