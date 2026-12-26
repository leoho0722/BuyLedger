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
        let pendingReads: [LedgerReadProbe.PendingRead]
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
            var pendingReads: [LedgerReadProbe.PendingRead] = []
            for probe in readProbes {
                pendingReads.append(try await probe.read())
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
        let pair: LedgerContentPair
        let damagedPhotos: [SharedLedgerReader.DamagedPhoto]
        let differences: [LedgerDifference]
        do throws(SharedLedgerError) {
            let snapshot = try await sharedReader.takeSnapshot()
            pair = LedgerContentPair(
                legacy: legacy,
                legacyReport: legacyReport,
                shared: snapshot,
                sharedReport: try await sharedReader.makeReport(of: snapshot)
            )
            damagedPhotos = try await sharedReader.damagedPhotos(in: snapshot, check: photoCheck)
            let sharedOrderCount = Int(snapshot.object.orderCount)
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
            differences = try pair.findDifferences()
        } catch {
            return LedgerComparisonResult(
                after: baseline.suspicion,
                dataIssues: [MigrationIssue(.checksumUnavailable, detail: error.resultCode)],
                legacyChecksum: legacyReport.checksum
            )
        }

        var readIssues: [MigrationIssue] = []
        for read in baseline.content.pendingReads {
            readIssues += await read.findIssues()
        }
        let dataIssues = makeIssues(of: differences, damagedPhotos: damagedPhotos)
        // 資料不同時讀取的結果與合計也會不同，不另外記下
        return LedgerComparisonResult(
            after: baseline.suspicion,
            dataIssues: dataIssues,
            resultIssues: dataIssues.isEmpty
                ? pair.findTotalDifferences().map { MigrationIssue($0) } + readIssues
                : [],
            legacyChecksum: legacyReport.checksum
        )
    }
}

// MARK: - Private Method

private extension LedgerComparison {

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
        let recordIssues = differences.map { MigrationIssue($0) }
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
}
