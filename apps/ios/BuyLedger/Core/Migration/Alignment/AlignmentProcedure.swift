//
//  AlignmentProcedure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import Foundation
import OSLog

/// 以共用資料庫為主時的比對：不同時以共用資料庫為準更新 SwiftData，不改動共用資料庫的紀錄
///
/// 使用者的存檔只等待取快照，之後照常寫進共用資料庫；寫回留到確認相同之後，中斷時下次啟動重做
struct AlignmentProcedure: Sendable {

    // MARK: - Properties

    /// 共用資料庫
    let ledger: SharedLedger

    /// 取快照時讓 SwiftData 停在同一筆寫入
    let coordinator: LedgerWriteCoordinator

    /// 對齊之前的冷備份
    let backup: LegacyStoreBackup

    /// 讀出共用資料庫的帳本
    let sharedReader: SharedLedgerReader

    /// 讀出 SwiftData 的帳本
    let legacyReader: LegacyLedgerReader

    /// 比較兩邊讀取結果的探針
    let readProbes: [LedgerReadProbe]

    /// 補回共用資料庫遺失或毀損的照片檔
    let photoRestorer: LedgerPhotoRestorer

    /// 以共用資料庫為準更新 SwiftData
    let alignment: ReverseAlignment

    /// 確認兩邊相同之後，對照兩邊的公式
    let formulaCheck: FormulaCheck

    /// 取得目前時間，用來計算花的時間
    let now: @Sendable () -> Date

    /// 記錄一件工作的摘要
    let recordSummary: @Sendable (MigrationSummary) -> Void
}

// MARK: - Nested Types

extension AlignmentProcedure {

    /// 結束時的狀況
    enum Outcome: Equatable, Sendable {

        /// 兩邊相同，之後的寫入繼續寫回 SwiftData
        ///
        /// - Parameter orderIDsMissingPhotos: 有照片在兩個資料庫都找不到的訂單編號，依編號排序
        case matched(orderIDsMissingPhotos: [String])

        /// 沒有做到相同，已經停止寫回
        ///
        /// - Parameter failure: 沒有相同的原因
        case stopped(AlignmentFailure)
    }
}

private extension AlignmentProcedure {

    /// 取快照時從共用資料庫讀出的內容
    struct Baseline: Sendable {

        /// 整份帳本，不含照片
        let snapshot: KotlinReference<SharedData.LedgerSnapshot>

        /// 遺失或毀損的照片；存檔換掉照片時會刪除舊檔，所以要在存檔恢復之前檢查
        let damagedPhotos: [SharedLedgerReader.DamagedPhoto]

        /// 已經讀過共用資料庫、還沒讀 SwiftData 的探針
        let pendingReads: [LedgerReadProbe.PendingRead]
    }

    /// 補回照片之後的一次比對
    struct Comparison {

        /// 兩邊的帳本
        let pair: LedgerContentPair

        /// 每筆訂單在兩個資料庫都找不到的照片雜湊
        let missingPhotos: [LedgerDifference.Key: Set<String>]

        /// 兩邊的差異
        let differences: [LedgerDifference]

        /// 比對的結果
        let result: LedgerComparisonResult

        /// 快照包含到哪一筆寫入
        let baseline: Int64

        /// 有照片在兩個資料庫都找不到的訂單編號，依編號排序
        var orderIDsMissingPhotos: [String] {
            missingPhotos.keys.sorted().map(\.text)
        }
    }

    /// 執行到目前的進度，失敗時仍然寫進摘要
    struct Progress {

        /// 對齊之前的比對，還沒比對完時為 `nil`
        var firstComparison: Comparison?

        /// 改動 SwiftData 的筆數，沒有對齊時為 `nil`
        var counts: ReverseAlignment.Counts?
    }
}

// MARK: - Internal Method

extension AlignmentProcedure {

    /// 比對一次，不同時對齊並再次確認
    ///
    /// - Parameters:
    ///   - photoCheck: 第一次比對時檢查共用資料庫照片檔的方式
    ///   - onSnapshotTaken: 共用資料庫的快照讀完，使用者的存檔不用再等時執行
    /// - Returns: 結束時的狀況
    func run(
        photoCheck: SharedLedgerReader.PhotoCheck,
        onSnapshotTaken: () -> Void = {}
    ) async -> Outcome {
        let startTime = now()
        var progress = Progress()
        let outcome: Outcome
        do throws(AlignmentFailure) {
            let comparison = try await matchStores(
                &progress,
                photoCheck: photoCheck,
                onSnapshotTaken: onSnapshotTaken
            )
            await formulaCheck.run(on: comparison.pair.legacy.orders)
            outcome = .matched(orderIDsMissingPhotos: comparison.orderIDsMissingPhotos)
        } catch {
            AppLogger.persistence.error("SwiftData 沒有和共用資料庫相同：\(error.rawValue, privacy: .public)")
            // 下次啟動先比對，確認相同之前不繼續寫回
            await coordinator.markUnverified()
            await coordinator.stop()
            outcome = .stopped(error)
        }
        if let comparison = progress.firstComparison {
            await recordSummary(
                of: comparison,
                counts: progress.counts,
                outcome: outcome,
                duration: now().timeIntervalSince(startTime)
            )
        }
        return outcome
    }
}

// MARK: - Private Method

private extension AlignmentProcedure {

    /// 最多更新 SwiftData 幾次；第二次仍然不同就停下
    var maximumAlignmentCount: Int { 2 }

    /// 比對並對齊到兩邊相同，記下結果後讓寫回繼續
    ///
    /// - Parameters:
    ///   - progress: 執行到目前的進度
    ///   - photoCheck: 第一次比對時檢查照片檔的方式
    ///   - onSnapshotTaken: 使用者的存檔不用再等時執行
    /// - Returns: 兩邊相同的那次比對
    /// - Throws: 沒有做到相同時丟出原因
    func matchStores(
        _ progress: inout Progress,
        photoCheck: SharedLedgerReader.PhotoCheck,
        onSnapshotTaken: () -> Void
    ) async throws(AlignmentFailure) -> Comparison {
        guard let status = await ledger.status() else {
            throw .sharedStoreUnreadable
        }
        if let refusal = alignment.refusal(for: status) {
            throw AlignmentFailure(refusal)
        }

        var comparison = try await compareStores(
            photoCheck: photoCheck,
            onSnapshotTaken: onSnapshotTaken
        )
        if photoCheck == .size, comparison.differences.contains(where: \.includesPhotos) {
            // 大小相同的毀損要讀過內容才看得出來；兩邊都沒有的照片不算差異，不可以每天都備份一次
            comparison = try await compareStores(photoCheck: .content)
        }
        progress.firstComparison = comparison
        let recorded = try await record(comparison)
        var alignmentCount = 0
        while !comparison.differences.isEmpty {
            guard alignmentCount < maximumAlignmentCount else {
                throw .notEqual
            }
            let counts = try await align(comparison, backupName: recorded?.backupName)
            progress.counts = (progress.counts ?? .init()).adding(counts)
            alignmentCount += 1
            // 對齊會略過內容毀損的照片，讀過內容才找得出來補回或記下
            comparison = try await compareStores(photoCheck: .content)
        }
        if alignmentCount > 0, !comparison.result.issues.isEmpty {
            // 資料相同之後才比得出讀取的結果，第一次比對沒有記到；這次也計入比對的次數
            _ = await ledger.recordPrimaryComparison(comparison.result, plannedBackupName: nil)
        }

        let isFinished = await finish(
            recorded,
            counts: &progress.counts,
            orderIDsMissingPhotos: comparison.orderIDsMissingPhotos
        )
        // 沒有記下結果時保留疑點，下次再比對一次
        await coordinator.resume(settlingThrough: isFinished ? comparison.baseline : nil)
        return comparison
    }

    /// 取兩個資料庫的快照，補回照片後比對
    ///
    /// - Parameters:
    ///   - photoCheck: 檢查共用資料庫照片檔的方式
    ///   - onSnapshotTaken: 使用者的存檔不用再等時執行
    /// - Returns: 比對的結果
    /// - Throws: 任何一邊讀不出來，或照片補不回去時丟出原因
    func compareStores(
        photoCheck: SharedLedgerReader.PhotoCheck,
        onSnapshotTaken: () -> Void = {}
    ) async throws(AlignmentFailure) -> Comparison {
        let baseline: LedgerWriteSnapshot<Baseline>
        do throws(PersistenceError) {
            baseline = try await takeSnapshot(photoCheck: photoCheck)
        } catch {
            throw failure(.sharedStoreUnreadable, from: error)
        }
        onSnapshotTaken()

        let legacy: LegacyLedgerSnapshot
        do throws(PersistenceError) {
            legacy = try await legacyReader.readLedger()
        } catch {
            throw failure(.legacyStoreUnreadable, from: error)
        }
        let missingPhotos: [LedgerDifference.Key: Set<String>]
        do throws(PersistenceError) {
            missingPhotos = try await photoRestorer.restore(baseline.content.damagedPhotos)
                .missingPhotos
        } catch {
            throw failure(.notWritten, from: error)
        }

        let pair: LedgerContentPair
        let differences: [LedgerDifference]
        do throws(SharedLedgerError) {
            let snapshot = baseline.content.snapshot
            pair = LedgerContentPair(
                legacy: legacy,
                shared: snapshot,
                sharedReport: try await sharedReader.makeReport(of: snapshot)
            )
            differences = try pair.findDifferences(missingPhotos: missingPhotos)
        } catch {
            throw failure(.sharedStoreUnreadable, from: error)
        }
        return Comparison(
            pair: pair,
            missingPhotos: missingPhotos,
            differences: differences,
            result: LedgerComparisonResult(
                after: baseline.suspicion,
                dataIssues: differences.map { MigrationIssue($0) },
                resultIssues: differences.isEmpty
                    ? await findResultIssues(in: pair, baseline.content.pendingReads)
                    : [],
                legacyChecksum: pair.legacyReport.checksum
            ),
            baseline: baseline.baseline
        )
    }

    /// 讀出共用資料庫的帳本、檢查照片檔並讀探針，之後的寫入先不寫回
    ///
    /// - Parameter photoCheck: 檢查照片檔的方式
    /// - Returns: 比對的基準
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`，這時寫回的許可不變
    func takeSnapshot(
        photoCheck: SharedLedgerReader.PhotoCheck
    ) async throws(PersistenceError) -> LedgerWriteSnapshot<Baseline> {
        try await coordinator.takeSnapshot {
            [sharedReader, readProbes] () async throws(PersistenceError) -> Baseline in
            let snapshot: KotlinReference<SharedData.LedgerSnapshot>
            let damagedPhotos: [SharedLedgerReader.DamagedPhoto]
            do throws(SharedLedgerError) {
                snapshot = try await sharedReader.takeSnapshot()
                damagedPhotos = try await sharedReader.damagedPhotos(
                    in: snapshot,
                    check: photoCheck
                )
            } catch {
                throw .fetchFailed(underlying: error)
            }
            var pendingReads: [LedgerReadProbe.PendingRead] = []
            for probe in readProbes {
                pendingReads.append(try await probe.read())
            }
            return Baseline(
                snapshot: snapshot,
                damagedPhotos: damagedPhotos,
                pendingReads: pendingReads
            )
        }
    }

    /// 資料相同時，找出金額合計與讀取結果的差異
    ///
    /// - Parameters:
    ///   - pair: 兩邊的帳本
    ///   - pendingReads: 已經讀過共用資料庫的探針
    /// - Returns: 要記下的問題，都相同時是空的
    func findResultIssues(
        in pair: LedgerContentPair,
        _ pendingReads: [LedgerReadProbe.PendingRead]
    ) async -> [MigrationIssue] {
        var issues = pair.findTotalDifferences().map { MigrationIssue($0) }
        for read in pendingReads {
            issues += await read.findIssues()
        }
        return issues
    }

    /// 記下第一次比對的結果；接著要對齊時，也記下冷備份的目錄名
    ///
    /// - Parameter comparison: 第一次比對
    /// - Returns: 進行中的對齊，包含之前中斷的；沒有不同而記不下時為 `nil`
    /// - Throws: 不能以共用資料庫為準，或有差異卻記不下時丟出原因
    func record(
        _ comparison: Comparison
    ) async throws(AlignmentFailure) -> SharedLedger.RecordedComparison? {
        let refusal = alignment.refusal(from: comparison.pair.legacy, to: comparison.pair.shared)
        let needsBackup = !comparison.differences.isEmpty && refusal == nil
        let recorded = await ledger.recordPrimaryComparison(
            comparison.result,
            plannedBackupName: needsBackup ? backup.makeName() : nil
        )
        if let refusal {
            throw AlignmentFailure(refusal)
        }
        guard recorded != nil || comparison.differences.isEmpty else {
            throw .comparisonNotRecorded
        }
        return recorded
    }

    /// 寫好冷備份後，把差異寫進 SwiftData
    ///
    /// - Parameters:
    ///   - comparison: 兩邊的內容與差異
    ///   - backupName: 冷備份的目錄名；已經寫好時沿用，才會是第一次改動之前的內容
    /// - Returns: 改動的筆數
    /// - Throws: 備份或寫入失敗時丟出原因
    func align(
        _ comparison: Comparison,
        backupName: String?
    ) async throws(AlignmentFailure) -> ReverseAlignment.Counts {
        guard let backupName else {
            throw .comparisonNotRecorded
        }
        guard backup.insufficientSpaceReason(reusing: backupName) == nil else {
            throw .insufficientSpace
        }
        guard backup.prepare(named: backupName) else {
            throw .backupFailed
        }
        do throws(PersistenceError) {
            return try await alignment.apply(
                comparison.differences,
                of: comparison.pair,
                missingPhotos: comparison.missingPhotos,
                backupName: backupName,
                // 使用者這時換了照片的訂單，由留在佇列的寫入補上
                skipsUnreadablePhotos: true
            )
        } catch {
            throw failure(.notWritten, from: error)
        }
    }

    /// 兩邊已經相同：記下對齊改動的筆數，並結束進行中的對齊
    ///
    /// - Parameters:
    ///   - recorded: 進行中的對齊
    ///   - counts: 改動的筆數；加上中斷之前刪除的，沒有對齊時不變
    ///   - orderIDsMissingPhotos: 有照片在兩個資料庫都找不到的訂單編號
    /// - Returns: 比對與結束是否都已經記下
    func finish(
        _ recorded: SharedLedger.RecordedComparison?,
        counts: inout ReverseAlignment.Counts?,
        orderIDsMissingPhotos: [String]
    ) async -> Bool {
        if let backupName = recorded?.backupName {
            var totalCounts = counts ?? .init()
            totalCounts.removedCount = max(
                totalCounts.removedCount,
                await ledger.countRemovals(recordedWith: backupName)
            )
            await ledger.recordAlignment(totalCounts, backupName: backupName)
            counts = totalCounts
        }
        let isFinished = await ledger.finishAlignment(orderIDsMissingPhotos: orderIDsMissingPhotos)
        return isFinished && recorded != nil
    }

    /// 記錄這次比對與對齊的摘要
    ///
    /// - Parameters:
    ///   - comparison: 對齊之前的比對
    ///   - counts: 改動的筆數，沒有對齊時為 `nil`
    ///   - outcome: 結束時的狀況
    ///   - duration: 花的秒數
    func recordSummary(
        of comparison: Comparison,
        counts: ReverseAlignment.Counts?,
        outcome: Outcome,
        duration: TimeInterval
    ) async {
        let orderCountMissingPhotos: Int
        let failure: AlignmentFailure?
        switch outcome {
        case .matched(let orderIDs):
            (orderCountMissingPhotos, failure) = (orderIDs.count, nil)

        case .stopped(let reason):
            (orderCountMissingPhotos, failure) = (comparison.orderIDsMissingPhotos.count, reason)
        }
        recordSummary(
            .aligned(
                MigrationAlignmentSummary(
                    comparison: MigrationComparisonSummary(
                        result: comparison.result,
                        recordCounts: comparison.pair.legacy.recordCounts,
                        status: await ledger.status(),
                        at: now()
                    ),
                    counts: counts,
                    orderCountMissingPhotos: orderCountMissingPhotos,
                    failure: failure,
                    durationSeconds: duration.elapsedWholeSeconds
                )
            )
        )
    }

    /// 記下底層的錯誤，再換成沒有相同的原因
    ///
    /// - Parameters:
    ///   - failure: 沒有相同的原因
    ///   - error: 底層的錯誤
    /// - Returns: 沒有相同的原因
    func failure(_ failure: AlignmentFailure, from error: any Error) -> AlignmentFailure {
        AppLogger.persistence.error("比對或對齊失敗：\(String(describing: error))")
        return failure
    }
}
