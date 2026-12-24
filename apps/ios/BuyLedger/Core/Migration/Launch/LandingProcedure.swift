//
//  LandingProcedure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import Foundation
import OSLog

/// 落地：把共用資料庫的資料寫回 SwiftData，確認相同後改回以 SwiftData 為主
///
/// 狀態檔改回之前中斷時，下次啟動重跑，只會寫剩下的差異；執行期間兩個資料庫都不可以有其他寫入
struct LandingProcedure: Sendable {

    // MARK: - Properties

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 共用資料庫
    let ledger: SharedLedger

    /// 落地之前的冷備份
    let backup: LandingBackup

    /// 讀取共用資料庫的快照
    let sharedReader: SharedLedgerReader

    /// 補回共用資料庫遺失或毀損的照片檔
    let photoRestorer: LedgerPhotoRestorer

    /// 以共用資料庫為準更新 SwiftData
    let alignment: ReverseAlignment

    /// 落地之後要結清的寫入序號
    let coordinator: LedgerWriteCoordinator

    /// 取得目前時間，用來記錄寫回完成的時間與花的時間
    let now: @Sendable () -> Date

    /// 記錄一件工作的摘要
    let recordSummary: @Sendable (MigrationSummary) -> Void
}

// MARK: - Internal Method

extension LandingProcedure {

    /// 把共用資料庫記為主要來源；之後才落地，落地中斷時下次啟動也會接著執行
    ///
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func makeSharedStorePrimary() async throws(MigrationStateError) {
        var landingTimes = [await ledger.status()?.landedAt]
        if case .established(let state) = stateStore.access {
            landingTimes.append(state.landedAt)
        }
        // 要晚於上次寫回的時間，共用資料庫才算有還沒寫回的資料
        try stateStore.recordSwitch(
            at: EpochMilliseconds(now()).later(than: landingTimes.compactMap(\.self))
        )
    }

    /// 執行一次落地；沒有完成時狀態檔不變，也不清空共用資料庫
    ///
    /// - Parameter status: 共用資料庫目前的遷移狀態
    /// - Returns: 沒有完成的原因，完成時為 `nil`
    func run(from status: SharedLedgerStatus) async -> LaunchBlockReason? {
        if let reason = backup.insufficientSpaceReason(reusing: status.landing.backupName) {
            return reason
        }

        let startTime = now()
        var counts = ReverseAlignment.Counts()
        let reason = await land(from: status, counting: &counts)
        if case .landingFailed(let failure, _) = reason {
            await ledger.recordLandingStop(failure)
        }
        recordSummary(
            .landed(
                MigrationLandingSummary(
                    reason: reason,
                    counts: counts,
                    duration: now().timeIntervalSince(startTime)
                )
            )
        )
        return reason
    }
}

// MARK: - Nested Types

private extension LandingProcedure {

    /// 寫回並確認的結果
    enum WriteBackResult {

        /// 兩邊已經相同
        case completed

        /// 共用資料庫不能當成準則，SwiftData 沒有改動
        ///
        /// - Parameter refusal: 不能開始的原因
        case refused(ReverseAlignment.Refusal)

        /// 沒有做完，或做完仍然不同
        ///
        /// - Parameter failure: 沒有完成的原因
        case failed(LandingFailure)
    }
}

// MARK: - Private Method

private extension LandingProcedure {

    /// 最多更新 SwiftData 幾次；第二次仍然不同就停下
    var maximumAlignmentCount: Int { 2 }

    /// 備份、寫回並改回以 SwiftData 為主
    ///
    /// - Parameters:
    ///   - status: 共用資料庫目前的遷移狀態
    ///   - counts: 累計改動 SwiftData 的筆數
    /// - Returns: 沒有完成的原因，完成時為 `nil`
    func land(
        from status: SharedLedgerStatus,
        counting counts: inout ReverseAlignment.Counts
    ) async -> LaunchBlockReason? {
        let switchedAt = switchTime(recordedIn: status)
        guard let attempt = await ledger.recordLandingAttempt(
            backupName: backup.makeName(),
            switchedAt: switchedAt
        ) else {
            return .landingFailed(.failed, attemptCount: nil)
        }
        let backupName = attempt.backupName ?? ""
        guard backup.prepare(named: backupName) else {
            return .landingFailed(.failed, attemptCount: attempt.attemptCount)
        }

        switch await writeBack(from: status, backupName: backupName, counting: &counts) {
        case .completed:
            // 之前中斷的那幾次刪除的也要算進去
            counts.removedCount = max(
                counts.removedCount,
                await ledger.countRemovals(recordedWith: backupName)
            )
            await ledger.recordAlignment(counts, backupName: backupName)

        case .refused(.importNotCompleted):
            return .sharedUnavailable(.importNotCompleted)

        case .refused(.sharedOrdersMissing):
            return .sharedUnavailable(.ordersMissing)

        case .failed(let failure):
            return .landingFailed(failure, attemptCount: attempt.attemptCount)
        }

        let landedAt = EpochMilliseconds(now()).later(than: [switchedAt])
        do throws(MigrationStateError) {
            try stateStore.recordLanding(at: landedAt)
        } catch {
            AppLogger.persistence.error("寫回完成沒有記進狀態檔：\(String(describing: error))")
            return .landingFailed(.failed, attemptCount: attempt.attemptCount)
        }
        // 共用資料庫的紀錄由啟動流程依狀態檔更新，中斷時下次啟動補做
        await coordinator.settle()
        return nil
    }

    /// 改用共用資料庫為主的時間；狀態檔與資料庫記錄的不同時以較晚的為準，都沒有時當成現在
    ///
    /// - Parameter status: 共用資料庫目前的遷移狀態
    /// - Returns: 寫回完成的時間必須晚於這個時間
    func switchTime(recordedIn status: SharedLedgerStatus) -> EpochMilliseconds {
        var recordedTimes = [status.switchedAt, status.landedAt].compactMap(\.self)
        if case .established(let state) = stateStore.access, let switchedAt = state.switchedAt {
            recordedTimes.append(switchedAt)
        }
        return recordedTimes.max() ?? EpochMilliseconds(now())
    }

    /// 補回照片、更新 SwiftData 並確認兩邊相同；仍不同時再更新一次
    ///
    /// - Parameters:
    ///   - status: 共用資料庫目前的遷移狀態
    ///   - backupName: 這次落地的冷備份目錄名
    ///   - counts: 累計改動 SwiftData 的筆數
    /// - Returns: 寫回的結果
    func writeBack(
        from status: SharedLedgerStatus,
        backupName: String,
        counting counts: inout ReverseAlignment.Counts
    ) async -> WriteBackResult {
        do throws(PersistenceError) {
            let snapshot = try await takeSnapshot()
            let missingPhotos = try await photoRestorer.restorePhotos(in: snapshot).missingPhotos
            for _ in 1...maximumAlignmentCount {
                switch try await alignment.align(
                    to: snapshot,
                    status: status,
                    missingPhotos: missingPhotos,
                    backupName: backupName
                ) {
                case .aligned(let newCounts):
                    counts.insertedCount += newCounts.insertedCount
                    counts.updatedCount += newCounts.updatedCount
                    counts.removedCount += newCounts.removedCount

                case .refused(let refusal):
                    return .refused(refusal)
                }

                let differences = try await alignment.remainingDifferences(
                    from: snapshot,
                    missingPhotos: missingPhotos
                )
                guard !differences.isEmpty else {
                    let orderIDs = missingPhotos.keys.sorted().map(\.text)
                    return orderIDs.isEmpty
                        ? .completed
                        : .failed(.photosMissing(orderIDs: orderIDs))
                }
                AppLogger.persistence.error("寫回之後仍有 \(differences.count) 筆不同")
            }
            return .failed(.notEqual)
        } catch {
            AppLogger.persistence.error("寫回 SwiftData 失敗：\(String(describing: error))")
            return .failed(.failed)
        }
    }

    /// 讀出共用資料庫的快照
    ///
    /// - Returns: 共用資料庫的快照
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func takeSnapshot() async throws(
        PersistenceError
    ) -> KotlinReference<SharedData.LedgerSnapshot> {
        do throws(SharedLedgerError) {
            return try await sharedReader.takeSnapshot()
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }
}
