//
//  ReverseAlignment.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation
import SwiftData

/// 以共用資料庫為準更新 SwiftData；中斷後以同一份共用資料庫重做，只會寫剩下的差異
///
/// 執行期間兩個資料庫都不可以有其他寫入
struct ReverseAlignment: Sendable {

    // MARK: - Properties

    /// 計算共用資料庫的逐筆雜湊、檢查與讀取照片
    let inspector: KotlinReference<SharedData.LedgerInspector>

    /// 刪除之前記下每一筆
    let journal: KotlinReference<SharedMigration.LandingJournal>

    /// 要更新的 SwiftData 帳本
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - Nested Types

extension ReverseAlignment {

    /// 對齊的結果
    enum Outcome: Equatable, Sendable {

        /// 已經把差異寫進 SwiftData
        ///
        /// - Parameter counts: 改動的筆數
        case aligned(Counts)

        /// 沒有開始，SwiftData 沒有改動
        ///
        /// - Parameter reason: 不能開始的原因
        case refused(Refusal)
    }

    /// 改動的筆數；同一筆訂單的內容與照片都改只算一次
    struct Counts: Equatable, Sendable {

        /// 新增的筆數
        var insertedCount = 0

        /// 更新的筆數
        var updatedCount = 0

        /// 刪除的筆數
        var removedCount = 0
    }

    /// 不能以共用資料庫為準的原因
    enum Refusal: Equatable, Sendable {

        /// 共用資料庫沒有匯入完成的標記
        case importNotCompleted

        /// 共用資料庫沒有訂單，SwiftData 卻有
        case sharedOrdersMissing
    }
}

// MARK: - Internal Method

extension ReverseAlignment {

    /// 把 SwiftData 改成和共用資料庫相同
    ///
    /// 照片以外的差異在同一次寫入內完成，之後才分批寫入照片；新增的訂單先沒有照片，中斷後仍看得出不同
    ///
    /// - Parameters:
    ///   - snapshot: 共用資料庫的快照
    ///   - status: 共用資料庫目前的遷移狀態
    ///   - missingPhotos: 每筆訂單找不到的照片雜湊；其餘的照片照常寫入，全部找不到時 SwiftData 的照片不變
    ///   - backupName: 改動之前的冷備份目錄名，記在每一筆刪除的紀錄
    /// - Returns: 改動的筆數，或不能開始的原因
    /// - Throws: 讀取或轉換失敗時丟出 `.fetchFailed(underlying:)`；
    ///   寫不進紀錄或 SwiftData 時丟出 `.saveFailed(underlying:)`
    func align(
        to snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        status: SharedLedgerStatus,
        missingPhotos: [LedgerDifference.Key: Set<String>],
        backupName: String
    ) async throws(PersistenceError) -> Outcome {
        guard status.importCompletedAt != nil else {
            return .refused(.importNotCompleted)
        }
        let legacy = try await legacyReader.readLedger()
        guard snapshot.object.orderCount > 0 || legacy.orders.isEmpty else {
            return .refused(.sharedOrdersMissing)
        }

        let differences = try await findDifferences(
            between: legacy,
            and: snapshot,
            missingPhotos: missingPhotos
        )
        try await writeRecords(for: differences, from: snapshot, backupName: backupName)
        let photoOrderIDs = differences
            .filter { needsPhotos($0, from: snapshot) }
            .map(\.key)
        try await writePhotos(
            ofOrders: Set(photoOrderIDs).sorted(),
            from: snapshot,
            missingPhotos: missingPhotos
        )

        let insertedCount = differences.filter { $0.kind == .onlyInShared }.count
        let removedCount = differences.filter { $0.kind == .onlyInLegacy }.count
        return .aligned(
            Counts(
                insertedCount: insertedCount,
                updatedCount: differences.count - insertedCount - removedCount,
                removedCount: removedCount
            )
        )
    }

    /// 讀過共用資料庫每張照片的內容後，確認 SwiftData 還有哪些不同
    ///
    /// - Parameters:
    ///   - snapshot: 共用資料庫的快照
    ///   - missingPhotos: 每筆訂單找不到的照片雜湊，只比對其餘的照片
    /// - Returns: 剩下的差異，兩邊相同時是空的
    /// - Throws: 讀取失敗，或有其他照片遺失或毀損時丟出 `.fetchFailed(underlying:)`
    func remainingDifferences(
        from snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        missingPhotos: [LedgerDifference.Key: Set<String>]
    ) async throws(PersistenceError) -> [LedgerDifference] {
        do throws(SharedLedgerError) {
            let damagedPhotos = try await sharedReader.damagedPhotos(in: snapshot, check: .content)
            let isExpected = damagedPhotos.allSatisfy { photo in
                missingPhotos[photo.orderID]?.contains(photo.sha256) == true
            }
            guard isExpected else {
                throw .failed(diagnosticCode: "photoFileDamaged")
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
        return try await findDifferences(
            between: legacyReader.readLedger(),
            and: snapshot,
            missingPhotos: missingPhotos
        )
    }
}

// MARK: - Private Method

private extension ReverseAlignment {

    /// 每次寫入最多更新幾筆訂單的照片
    var photoBatchSize: Int { 50 }

    /// 讀出 SwiftData 的帳本
    var legacyReader: LegacyLedgerReader {
        LegacyLedgerReader(database: database)
    }

    /// 讀出共用資料庫的帳本
    var sharedReader: SharedLedgerReader {
        SharedLedgerReader(inspector: inspector)
    }

    /// SwiftData 的訂單和找出差異時不同
    var legacyLedgerChangedError: PersistenceError {
        .saveFailed(underlying: SharedLedgerError.failed(diagnosticCode: "legacyLedgerChanged"))
    }

    /// 找出兩邊的差異；有照片找不到的訂單，只要其餘的照片都在就不算照片不同
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 的帳本
    ///   - snapshot: 共用資料庫的快照
    ///   - missingPhotos: 每筆訂單找不到的照片雜湊
    /// - Returns: 兩邊的差異
    /// - Throws: 算不出共用資料庫的雜湊或找不出不同的欄位時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func findDifferences(
        between legacy: LegacyLedgerSnapshot,
        and snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        missingPhotos: [LedgerDifference.Key: Set<String>]
    ) async throws(PersistenceError) -> [LedgerDifference] {
        let legacyHashes = Dictionary(
            grouping: missingPhotos.isEmpty ? [] : legacy.orders,
            by: { LedgerDifference.Key($0.id) }
        )
            .mapValues { $0.map(\.photoHashes) }
        do throws(SharedLedgerError) {
            let report = try await sharedReader.makeReport(of: snapshot)
            let differences = try LedgerDifference.find(
                legacy: LedgerDifference.Side(
                    legacy: legacy,
                    records: LedgerDatasetChecksum(snapshot: legacy).report().records
                ),
                shared: LedgerDifference.Side(shared: snapshot, records: report.object.records)
            )
            return differences.compactMap { difference in
                guard difference.entity == .order,
                      let missingHashes = missingPhotos[difference.key] else {
                    return difference
                }
                let availableHashes = availablePhotoHashes(
                    ofOrder: difference.key,
                    in: snapshot,
                    excluding: missingHashes
                )
                let isUpToDate = availableHashes.isEmpty
                    || legacyHashes[difference.key]?.allSatisfy { $0 == availableHashes } == true
                return isUpToDate ? difference.excludingPhotos() : difference
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 共用資料庫中一筆訂單還找得到的照片
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - snapshot: 共用資料庫的快照
    ///   - missingHashes: 找不到的照片雜湊
    /// - Returns: 依照片順序的雜湊
    func availablePhotoHashes(
        ofOrder orderID: LedgerDifference.Key,
        in snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        excluding missingHashes: Set<String>
    ) -> [String] {
        snapshot.object.photoHashes(orderId: orderID.text).filter { !missingHashes.contains($0) }
    }

    /// 在同一次寫入內更新照片以外的差異；沒有差異時不寫入
    ///
    /// - Parameters:
    ///   - differences: 兩邊的差異
    ///   - snapshot: 共用資料庫的快照
    ///   - backupName: 改動之前的冷備份目錄名
    /// - Throws: 有讀不懂的值時丟出 `.fetchFailed(underlying: SharedLedgerError)`；
    ///   寫不進紀錄或 SwiftData 時丟出 `.saveFailed(underlying:)`
    func writeRecords(
        for differences: [LedgerDifference],
        from snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        backupName: String
    ) async throws(PersistenceError) {
        let recordDifferences = differences.compactMap { $0.excludingPhotos() }
        guard !recordDifferences.isEmpty else {
            return
        }
        let plan: AlignmentPlan
        do throws(SharedLedgerError) {
            plan = try AlignmentPlan(differences: recordDifferences, snapshot: snapshot)
        } catch {
            throw .fetchFailed(underlying: error)
        }

        try await recordRemovals(in: recordDifferences, backupName: backupName)
        try await database.write { context throws(PersistenceError) in
            try AlignmentWriter(context: context).apply(plan)
        }
    }

    /// 刪除之前先記下每一筆；相同的問題只會留一筆，帶著備份名稱才分得出是哪一次寫回刪除的
    ///
    /// - Parameters:
    ///   - differences: 照片以外的差異
    ///   - backupName: 改動之前的冷備份目錄名
    /// - Throws: 寫不進去時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func recordRemovals(
        in differences: [LedgerDifference],
        backupName: String
    ) async throws(PersistenceError) {
        let findings = differences.filter { $0.kind == .onlyInLegacy }.map { difference in
            KotlinReference(
                SharedMigration.MigrationFinding(
                    code: MigrationFindingCode.alignmentRemoved.rawValue,
                    entity: difference.entity.rawValue,
                    reference: difference.reference,
                    detail: backupName
                )
            )
        }
        guard !findings.isEmpty else {
            return
        }
        do throws(SharedLedgerError) {
            let isRecorded = try await SharedLedgerError.mapCall {
                try await journal.object.recordRemovals(findings: findings.map(\.object))
            }
            guard isRecorded else {
                throw .failed(diagnosticCode: "removalsNotRecorded")
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 差異寫進 SwiftData 之後，這筆訂單的照片是否還要重寫
    ///
    /// - Parameters:
    ///   - difference: 一筆差異
    ///   - snapshot: 共用資料庫的快照
    /// - Returns: 要重寫照片時為 `true`
    func needsPhotos(
        _ difference: LedgerDifference,
        from snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) -> Bool {
        guard difference.entity == .order else {
            return false
        }
        switch difference.kind {
        case .onlyInLegacy:
            // 編號重複的訂單只留下一筆，挑選時沒有比對照片
            return !snapshot.object.orders(ids: [difference.key.text]).isEmpty

        case .onlyInShared:
            return !snapshot.object.photoHashes(orderId: difference.key.text).isEmpty

        case .changed:
            return difference.includesPhotos
        }
    }

    /// 分批把照片寫進 SwiftData，一次只從共用資料庫讀出一批
    ///
    /// - Parameters:
    ///   - orderIDs: 要重寫照片的訂單；照片全部找不到的不寫入
    ///   - snapshot: 共用資料庫的快照
    ///   - missingPhotos: 每筆訂單找不到的照片雜湊
    /// - Throws: 照片讀不出來或內容不符時丟出 `.fetchFailed(underlying: SharedLedgerError)`；
    ///   寫不進 SwiftData 時丟出 `.saveFailed(underlying:)`
    func writePhotos(
        ofOrders orderIDs: [LedgerDifference.Key],
        from snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        missingPhotos: [LedgerDifference.Key: Set<String>]
    ) async throws(PersistenceError) {
        let writableIDs = orderIDs.filter { orderID in
            guard let missingHashes = missingPhotos[orderID] else {
                return true
            }
            return !availablePhotoHashes(ofOrder: orderID, in: snapshot, excluding: missingHashes)
                .isEmpty
        }
        for start in stride(from: 0, to: writableIDs.count, by: photoBatchSize) {
            var photosByOrderID: [LedgerDifference.Key: [Data]] = [:]
            for orderID in writableIDs[start...].prefix(photoBatchSize) {
                photosByOrderID[orderID] = try await readSharedPhotos(
                    ofOrder: orderID,
                    in: snapshot,
                    excluding: missingPhotos[orderID] ?? []
                )
            }
            try await writePhotos(photosByOrderID)
        }
    }

    /// 在同一次寫入內取代多筆訂單的照片
    ///
    /// - Parameter photosByOrderID: 每筆訂單的全部照片
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`；
    ///   有訂單不是剛好一筆，或寫不進 SwiftData 時丟出 `.saveFailed(underlying:)`
    func writePhotos(
        _ photosByOrderID: [LedgerDifference.Key: [Data]]
    ) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            let ids = photosByOrderID.keys.map(\.text)
            var descriptor = FetchDescriptor<OrderRecord>(
                predicate: #Predicate<OrderRecord> { ids.contains($0.id) }
            )
            descriptor.propertiesToFetch = OrderRecord.propertiesToFetchExcludingPhotos
            let records = try PersistenceError.mapFetch {
                try context.fetch(descriptor)
            }
            var remainingPhotos = photosByOrderID
            for record in records {
                let orderID = LedgerDifference.Key(record.id)
                guard let photos = remainingPhotos.removeValue(forKey: orderID) else {
                    throw legacyLedgerChangedError
                }
                record.photos = photos
            }
            guard remainingPhotos.isEmpty else {
                throw legacyLedgerChangedError
            }
        }
    }

    /// 讀出共用資料庫中一筆訂單的照片，並確認每一張都和快照相同
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - snapshot: 共用資料庫的快照
    ///   - missingHashes: 找不到而略過的照片雜湊
    /// - Returns: 依照片順序的內容
    /// - Throws: 照片讀不出來，或和快照不同時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func readSharedPhotos(
        ofOrder orderID: LedgerDifference.Key,
        in snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        excluding missingHashes: Set<String>
    ) async throws(PersistenceError) -> [Data] {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await inspector.object.fetchPhotos(
                    orderId: orderID.text,
                    excludedHashes: Array(missingHashes)
                )
            }
            switch result.sealedType() {
            case .loaded(let result):
                let photos = try result.value.photos.map { photo throws(SharedLedgerError) in
                    do {
                        return try Data(contentsOf: URL(filePath: photo.path))
                    } catch {
                        throw .failed(diagnosticCode: "photoFileUnreadable")
                    }
                }
                let expectedHashes = availablePhotoHashes(
                    ofOrder: orderID,
                    in: snapshot,
                    excluding: missingHashes
                )
                guard photos.map(\.sha256) == expectedHashes else {
                    throw .failed(diagnosticCode: "photoFileDamaged")
                }
                return photos

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }
}
