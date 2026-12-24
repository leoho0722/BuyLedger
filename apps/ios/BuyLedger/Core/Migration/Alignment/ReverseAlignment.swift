//
//  ReverseAlignment.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation
import OSLog
import SwiftData

/// 以共用資料庫為準更新 SwiftData；中斷後以同一份共用資料庫重做，只會寫剩下的差異
///
/// 執行期間 SwiftData 不可以有其他寫入；共用資料庫有寫入時，呼叫端要重新取快照確認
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

        // MARK: - Internal Method

        /// 加上另一次改動的筆數
        ///
        /// - Parameter other: 另一次改動的筆數
        /// - Returns: 兩次合計的筆數
        func adding(_ other: Self) -> Self {
            Self(
                insertedCount: insertedCount + other.insertedCount,
                updatedCount: updatedCount + other.updatedCount,
                removedCount: removedCount + other.removedCount
            )
        }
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
        if let refusal = refusal(for: status) {
            return .refused(refusal)
        }
        let legacy = try await legacyReader.readLedger()
        if let refusal = refusal(from: legacy, to: snapshot) {
            return .refused(refusal)
        }

        let pair = try await makePair(of: legacy, and: snapshot)
        return .aligned(
            try await apply(
                try findDifferences(in: pair, missingPhotos: missingPhotos),
                of: pair,
                missingPhotos: missingPhotos,
                backupName: backupName
            )
        )
    }

    /// 能不能以共用資料庫的內容為準
    ///
    /// - Parameter status: 共用資料庫目前的遷移狀態
    /// - Returns: 沒有匯入完成時不能開始的原因
    func refusal(for status: SharedLedgerStatus) -> Refusal? {
        status.importCompletedAt == nil ? .importNotCompleted : nil
    }

    /// 能不能把 SwiftData 改成共用資料庫的內容
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 的帳本
    ///   - snapshot: 共用資料庫的快照
    /// - Returns: 共用資料庫沒有訂單而 SwiftData 有時不能開始的原因
    func refusal(
        from legacy: LegacyLedgerSnapshot,
        to snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) -> Refusal? {
        snapshot.object.orderCount == 0 && !legacy.orders.isEmpty ? .sharedOrdersMissing : nil
    }

    /// 把已經找出的差異寫進 SwiftData；呼叫端要先確認沒有不能開始的原因
    ///
    /// - Parameters:
    ///   - differences: 兩邊的差異
    ///   - pair: 找出差異時兩邊的帳本
    ///   - missingPhotos: 每筆訂單找不到的照片雜湊
    ///   - backupName: 改動之前的冷備份目錄名，記在每一筆刪除的紀錄
    ///   - skipsUnreadablePhotos: 是否略過照片和快照不同的訂單；共用資料庫可以繼續寫入時，照片可能在取快照之後換掉
    /// - Returns: 改動的筆數
    /// - Throws: 讀取或轉換失敗時丟出 `.fetchFailed(underlying:)`；
    ///   寫不進紀錄或 SwiftData 時丟出 `.saveFailed(underlying:)`
    func apply(
        _ differences: [LedgerDifference],
        of pair: LedgerContentPair,
        missingPhotos: [LedgerDifference.Key: Set<String>],
        backupName: String,
        skipsUnreadablePhotos: Bool = false
    ) async throws(PersistenceError) -> Counts {
        try await writeRecords(for: differences, from: pair.shared, backupName: backupName)
        let photoOrderIDs = differences
            .filter { needsPhotos($0, from: pair.shared) }
            .map(\.key)
        try await writePhotos(
            ofOrders: Set(photoOrderIDs).sorted(),
            from: pair,
            missingPhotos: missingPhotos,
            skipsUnreadablePhotos: skipsUnreadablePhotos
        )

        let insertedCount = differences.filter { $0.kind == .onlyInShared }.count
        let removedCount = differences.filter { $0.kind == .onlyInLegacy }.count
        return Counts(
            insertedCount: insertedCount,
            updatedCount: differences.count - insertedCount - removedCount,
            removedCount: removedCount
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
        let pair = try await makePair(of: legacyReader.readLedger(), and: snapshot)
        return try findDifferences(in: pair, missingPhotos: missingPhotos)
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

    /// 計算共用資料庫的逐筆雜湊，和 SwiftData 的帳本放在一起
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 的帳本
    ///   - snapshot: 共用資料庫的快照
    /// - Returns: 兩邊的帳本
    /// - Throws: 算不出共用資料庫的雜湊時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func makePair(
        of legacy: LegacyLedgerSnapshot,
        and snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) async throws(PersistenceError) -> LedgerContentPair {
        do throws(SharedLedgerError) {
            return LedgerContentPair(
                legacy: legacy,
                shared: snapshot,
                sharedReport: try await sharedReader.makeReport(of: snapshot)
            )
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 找出兩邊的差異
    ///
    /// - Parameters:
    ///   - pair: 兩邊的帳本
    ///   - missingPhotos: 每筆訂單找不到的照片雜湊
    /// - Returns: 兩邊的差異
    /// - Throws: 找不出不同的欄位時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func findDifferences(
        in pair: LedgerContentPair,
        missingPhotos: [LedgerDifference.Key: Set<String>]
    ) throws(PersistenceError) -> [LedgerDifference] {
        do throws(SharedLedgerError) {
            return try pair.findDifferences(missingPhotos: missingPhotos)
        } catch {
            throw .fetchFailed(underlying: error)
        }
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
    ///   - pair: 兩邊的帳本
    ///   - missingPhotos: 每筆訂單找不到的照片雜湊
    ///   - skipsUnreadablePhotos: 是否略過照片和快照不同的訂單
    /// - Throws: 照片讀不出來或內容不符時丟出 `.fetchFailed(underlying: SharedLedgerError)`；
    ///   寫不進 SwiftData 時丟出 `.saveFailed(underlying:)`
    func writePhotos(
        ofOrders orderIDs: [LedgerDifference.Key],
        from pair: LedgerContentPair,
        missingPhotos: [LedgerDifference.Key: Set<String>],
        skipsUnreadablePhotos: Bool
    ) async throws(PersistenceError) {
        let writableIDs = orderIDs.filter { orderID in
            guard let missingHashes = missingPhotos[orderID] else {
                return true
            }
            return !pair.availablePhotoHashes(ofOrder: orderID, excluding: missingHashes).isEmpty
        }
        for start in stride(from: 0, to: writableIDs.count, by: photoBatchSize) {
            var photosByOrderID: [LedgerDifference.Key: [Data]] = [:]
            for orderID in writableIDs[start...].prefix(photoBatchSize) {
                do throws(SharedLedgerError) {
                    photosByOrderID[orderID] = try await readSharedPhotos(
                        ofOrder: orderID,
                        in: pair,
                        excluding: missingPhotos[orderID] ?? []
                    )
                } catch {
                    guard skipsUnreadablePhotos else {
                        throw .fetchFailed(underlying: error)
                    }
                    AppLogger.persistence.info(
                        "略過一筆訂單的照片：\(error.resultCode, privacy: .public)"
                    )
                }
            }
            try await writePhotos(photosByOrderID)
        }
    }

    /// 在同一次寫入內取代多筆訂單的照片
    ///
    /// - Parameter photosByOrderID: 每筆訂單的全部照片；沒有訂單時不寫入
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`；
    ///   有訂單不是剛好一筆，或寫不進 SwiftData 時丟出 `.saveFailed(underlying:)`
    func writePhotos(
        _ photosByOrderID: [LedgerDifference.Key: [Data]]
    ) async throws(PersistenceError) {
        guard !photosByOrderID.isEmpty else {
            return
        }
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
    ///   - pair: 兩邊的帳本
    ///   - missingHashes: 找不到而略過的照片雜湊
    /// - Returns: 依照片順序的內容
    /// - Throws: 照片讀不出來，或和快照不同時丟出 `SharedLedgerError`
    func readSharedPhotos(
        ofOrder orderID: LedgerDifference.Key,
        in pair: LedgerContentPair,
        excluding missingHashes: Set<String>
    ) async throws(SharedLedgerError) -> [Data] {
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
            let expectedHashes = pair.availablePhotoHashes(
                ofOrder: orderID,
                excluding: missingHashes
            )
            guard photos.map(\.sha256) == expectedHashes else {
                throw .failed(diagnosticCode: "photoFileDamaged")
            }
            return photos

        case .failed(let result):
            throw SharedLedgerError(result.value.failure)
        }
    }
}
