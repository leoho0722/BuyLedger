//
//  LedgerComparison.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData

/// 比對兩個資料庫的紀錄、金額合計、照片與讀取結果；只讀取，不改動兩邊的資料
///
/// 使用者的存檔只等待取快照時的 SwiftData 讀取，其餘都在存檔恢復之後才讀；這段期間的寫入先不在共用資料庫重做
struct LedgerComparison: Sendable {

    // MARK: - Properties

    /// 取快照時讓共用資料庫停在同一筆寫入
    let coordinator: LedgerWriteCoordinator

    /// 讀出 SwiftData 的帳本
    let legacyReader: LegacyLedgerReader

    /// 讀出共用資料庫的帳本
    let sharedReader: SharedLedgerReader

    /// 比較兩邊讀取結果的探針
    let readProbes: [LedgerReadProbe]
}

// MARK: - Nested Types

extension LedgerComparison {

    /// 取快照時從 SwiftData 讀出的內容
    struct Baseline: Sendable {

        /// 整份帳本，不含照片
        let ledger: LegacyLedgerSnapshot

        /// 已經讀過 SwiftData、還沒讀共用資料庫的探針
        let pendingReads: [PendingRead]
    }

    /// 已經讀過 SwiftData 的探針
    struct PendingRead: Sendable {

        /// 寫進問題紀錄的操作名稱
        let operationName: String

        /// 讀共用資料庫並和 SwiftData 的結果比較
        let compareSecondary: LedgerReadProbe.CompareSecondary
    }
}

private extension LedgerComparison {

    /// 共用資料庫的內容
    struct SharedLedgerContent {

        /// 帳本的快照
        let snapshot: KotlinReference<SharedData.LedgerSnapshot>

        /// 逐筆雜湊與金額合計
        let report: KotlinReference<SharedData.RawDatasetReport>

        /// 遺失或大小不符的照片
        let damagedPhotos: [SharedLedgerReader.DamagedPhoto]
    }
}

// MARK: - Internal Method

extension LedgerComparison {

    /// 讀出 SwiftData 的帳本與探針，之後的寫入先不重做；呼叫端比對完要恢復或停止重做
    ///
    /// - Returns: 比對的基準
    /// - Throws: 讀取 SwiftData 失敗時丟出 `.fetchFailed(underlying:)`，這時重做的許可不變
    func takeSnapshot() async throws(PersistenceError) -> LedgerWriteSnapshot<Baseline> {
        try await coordinator.takeSnapshot {
            [legacyReader, readProbes] () async throws(PersistenceError) -> Baseline in
            let ledger = try await legacyReader.readRows()
            var pendingReads: [PendingRead] = []
            for probe in readProbes {
                pendingReads.append(
                    PendingRead(
                        operationName: probe.operationName,
                        compareSecondary: try await probe.readPrimary()
                    )
                )
            }
            return Baseline(ledger: ledger, pendingReads: pendingReads)
        }
    }

    /// 以快照比對兩個資料庫
    ///
    /// - Parameters:
    ///   - baseline: `takeSnapshot()` 讀出的基準
    ///   - photoCheck: 檢查共用資料庫照片檔的方式
    /// - Returns: 比對的結果；共用資料庫讀不出來也算資料不同
    /// - Throws: 讀取 SwiftData 失敗時丟出 `.fetchFailed(underlying:)`
    func compare(
        _ baseline: LedgerWriteSnapshot<Baseline>,
        photoCheck: SharedLedgerReader.PhotoCheck = .size
    ) async throws(PersistenceError) -> LedgerComparisonResult {
        let legacy = try await legacyReader.addingPhotoHashes(to: baseline.content.ledger)
        let legacyReport = LedgerDatasetChecksum(snapshot: legacy).report()
        let shared: SharedLedgerContent
        let differences: [LedgerDifference]
        do throws(SharedLedgerError) {
            shared = try await readSharedLedger(photoCheck: photoCheck)
            let sharedOrderCount = Int(shared.snapshot.object.orderCount)
            guard !legacy.orders.isEmpty || sharedOrderCount == 0 else {
                return LedgerComparisonResult(
                    outcome: .legacyStoreEmpty,
                    issues: [
                        MigrationIssue(
                            .legacyStoreEmpty,
                            entity: .order,
                            detail: "source=0 shared=\(sharedOrderCount)"
                        ),
                    ],
                    legacyChecksum: legacyReport.checksum
                )
            }
            differences = try LedgerDifference.find(
                legacy: LedgerDifference.Side(legacy: legacy, records: legacyReport.records),
                shared: LedgerDifference.Side(
                    shared: shared.snapshot,
                    records: shared.report.object.records
                )
            )
        } catch {
            return makeResult(
                after: baseline.suspicion,
                dataIssues: [MigrationIssue(.checksumUnavailable, detail: error.resultCode)],
                legacyChecksum: legacyReport.checksum
            )
        }

        // 確認照片時會先重做保留的寫入，讀取要在那之前比，兩邊才是同一個時點
        let readIssues = await compareReads(baseline.content.pendingReads)
        let dataIssues = makeIssues(
            of: try await confirmingPhotos(in: differences),
            damagedPhotos: shared.damagedPhotos
        )
        guard dataIssues.isEmpty else {
            // 資料不同時讀取的結果與合計也會不同，不另外記下
            return makeResult(
                after: baseline.suspicion,
                dataIssues: dataIssues,
                legacyChecksum: legacyReport.checksum
            )
        }

        let totalIssues = makeTotalIssues(
            legacy: legacyReport.controlTotals,
            shared: shared.report
        )
        return makeResult(
            after: baseline.suspicion,
            resultIssues: totalIssues + readIssues,
            legacyChecksum: legacyReport.checksum
        )
    }
}

// MARK: - Private Method

private extension LedgerComparison {

    /// 依差異決定結果
    ///
    /// - Parameters:
    ///   - suspicion: 比對之前兩邊可能不同的原因
    ///   - dataIssues: 資料的差異
    ///   - resultIssues: 金額合計與讀取結果的差異
    ///   - legacyChecksum: SwiftData 的資料集 checksum
    /// - Returns: 比對的結果
    func makeResult(
        after suspicion: MirrorSequenceTracker.Suspicion?,
        dataIssues: [MigrationIssue] = [],
        resultIssues: [MigrationIssue] = [],
        legacyChecksum: String
    ) -> LedgerComparisonResult {
        LedgerComparisonResult(
            outcome: ComparisonOutcome(
                suspicion: suspicion,
                isDataEqual: dataIssues.isEmpty,
                areResultsEqual: resultIssues.isEmpty
            ),
            issues: dataIssues + resultIssues,
            legacyChecksum: legacyChecksum
        )
    }

    /// 讀出共用資料庫的帳本並確認照片檔
    ///
    /// - Parameter photoCheck: 檢查照片檔的方式
    /// - Returns: 共用資料庫的內容
    /// - Throws: 任何一步讀取失敗時丟出 `SharedLedgerError`
    func readSharedLedger(
        photoCheck: SharedLedgerReader.PhotoCheck
    ) async throws(SharedLedgerError) -> SharedLedgerContent {
        let snapshot = try await sharedReader.takeSnapshot()
        return SharedLedgerContent(
            snapshot: snapshot,
            report: try await sharedReader.makeReport(of: snapshot),
            damagedPhotos: try await sharedReader.damagedPhotos(in: snapshot, check: photoCheck)
        )
    }

    /// 重讀照片不同的訂單，去掉只是因為比對期間換了照片而不同的
    ///
    /// SwiftData 的照片在取快照之後才讀，可能已經包含還沒重做的寫入；先重做那些寫入，兩邊才能再比一次
    ///
    /// - Parameter differences: 第一次比對的差異
    /// - Returns: 重讀之後仍然存在的差異
    /// - Throws: 讀取 SwiftData 失敗時丟出 `.fetchFailed(underlying:)`
    func confirmingPhotos(
        in differences: [LedgerDifference]
    ) async throws(PersistenceError) -> [LedgerDifference] {
        let orderIDs = Set(differences.filter(\.includesPhotos).map(\.key))
        guard !orderIDs.isEmpty else {
            return differences
        }

        typealias PhotoHashes = [LedgerDifference.Key: [String]]
        let legacyHashes = try await coordinator.takeSnapshot {
            [legacyReader] () async throws(PersistenceError) -> PhotoHashes in
            var hashes: PhotoHashes = [:]
            for orderID in orderIDs {
                hashes[orderID] = try await legacyReader.readOrders(withID: orderID)
                    .flatMap(\.photoHashes)
            }
            return hashes
        }
        let sharedSnapshot: KotlinReference<SharedData.LedgerSnapshot>
        do throws(SharedLedgerError) {
            sharedSnapshot = try await sharedReader.takeSnapshot()
        } catch {
            return differences
        }

        return differences.compactMap { difference in
            guard difference.includesPhotos else {
                return difference
            }
            let sharedHashes = sharedSnapshot.object.photoHashes(orderId: difference.key.text)
            return legacyHashes.content[difference.key] == sharedHashes
                ? difference.excludingPhotos()
                : difference
        }
    }

    /// 把資料的差異轉成問題紀錄
    ///
    /// - Parameters:
    ///   - differences: 兩邊的差異
    ///   - damagedPhotos: 共用資料庫遺失或毀損的照片檔
    /// - Returns: 要記下的問題
    func makeIssues(
        of differences: [LedgerDifference],
        damagedPhotos: [SharedLedgerReader.DamagedPhoto]
    ) -> [MigrationIssue] {
        let recordIssues = differences.map { difference in
            MigrationIssue(
                .shadowRecordMismatch,
                entity: difference.entity,
                reference: difference.reference,
                detail: difference.detail
            )
        }
        let photoIssues = Set(damagedPhotos.map(\.orderID)).sorted().map { orderID in
            MigrationIssue(
                .shadowRecordMismatch,
                entity: .order,
                reference: orderID.text,
                detail: "photoFile"
            )
        }
        return recordIssues + photoIssues
    }

    /// 比較依幣別的金額合計
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 的合計
    ///   - report: 共用資料庫的計算結果
    /// - Returns: 每個不同的幣別一個問題，只有幣別與合計的名稱
    func makeTotalIssues(
        legacy: [LedgerDatasetReport.CurrencyTotal],
        shared report: KotlinReference<SharedData.RawDatasetReport>
    ) -> [MigrationIssue] {
        typealias Totals = LedgerTotalDifference.Totals
        let legacyTotals = legacy.map { total in
            (
                total.currency,
                Totals(
                    orderCount: total.orderCount,
                    chargedAmount: total.chargedAmount.text,
                    itemCost: total.itemCost.text
                )
            )
        }
        let sharedTotals = report.object.controlTotals.map { total in
            (
                total.currency,
                Totals(
                    orderCount: Int(total.orderCount),
                    chargedAmount: total.chargedAmount,
                    itemCost: total.itemCost
                )
            )
        }

        return LedgerTotalDifference
            .find(
                // Swift 把不同的 Unicode 寫法視為同一個鍵，幣別代碼不是標準寫法時可能重複
                legacy: Dictionary(legacyTotals) { first, _ in first },
                shared: Dictionary(sharedTotals) { first, _ in first }
            )
            .map { difference in
                MigrationIssue(
                    .shadowTotalMismatch,
                    entity: .order,
                    reference: difference.currency,
                    detail: difference.totalNames.joined(separator: ", ")
                )
            }
    }

    /// 以共用資料庫完成每一個探針
    ///
    /// - Parameter pendingReads: 已經讀過 SwiftData 的探針
    /// - Returns: 結果不同的讀取；只有一邊交回的紀錄各記一個問題
    func compareReads(_ pendingReads: [PendingRead]) async -> [MigrationIssue] {
        var issues: [MigrationIssue] = []
        for read in pendingReads {
            switch await read.compareSecondary() {
            case .same:
                break

            case .different(let difference):
                let detail = difference.detail(of: read.operationName)
                if difference.unmatchedRecords.isEmpty {
                    issues.append(MigrationIssue(.shadowReadMismatch, detail: detail))
                }
                issues += difference.unmatchedRecords.map { record in
                    MigrationIssue(
                        .shadowReadMismatch,
                        entity: record.entity,
                        reference: record.id.text,
                        detail: detail
                    )
                }

            case .unknown:
                issues.append(MigrationIssue(.shadowReadMismatch, detail: read.operationName))
            }
        }
        return issues
    }
}
