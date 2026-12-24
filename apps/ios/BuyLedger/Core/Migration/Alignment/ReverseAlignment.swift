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

    /// 計算共用資料庫的逐筆雜湊與檢查照片
    let inspector: KotlinReference<SharedData.LedgerInspector>

    /// 讀取共用資料庫的照片
    let orderLedger: KotlinReference<SharedData.OrderLedger>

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
        let insertedCount: Int

        /// 更新的筆數
        let updatedCount: Int

        /// 刪除的筆數
        let removedCount: Int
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
    ///   - orderIDsMissingPhotos: 共用資料庫有照片找不到的訂單，它們在 SwiftData 的照片不變
    /// - Returns: 改動的筆數，或不能開始的原因
    /// - Throws: 讀取或轉換失敗時丟出 `.fetchFailed(underlying:)`；
    ///   寫不進紀錄或 SwiftData 時丟出 `.saveFailed(underlying:)`
    func align(
        to snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        status: SharedLedgerStatus,
        orderIDsMissingPhotos: Set<LedgerDifference.Key>
    ) async throws(PersistenceError) -> Outcome {
        guard status.importCompletedAt != nil else {
            return .refused(.importNotCompleted)
        }
        let legacy = try await reader.readLegacyLedger()
        guard snapshot.object.orderCount > 0 || legacy.orders.isEmpty else {
            return .refused(.sharedOrdersMissing)
        }

        let differences = try await findDifferences(
            between: legacy,
            and: snapshot,
            orderIDsMissingPhotos: orderIDsMissingPhotos
        )
        try await writeRecords(for: differences, from: snapshot)
        let photoOrderIDs = differences
            .filter { needsPhotos($0, from: snapshot) }
            .map(\.key)
        try await writePhotos(
            ofOrders: Set(photoOrderIDs).subtracting(orderIDsMissingPhotos).sorted(),
            from: snapshot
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
    ///   - orderIDsMissingPhotos: 共用資料庫有照片找不到的訂單，不比對它們的照片
    /// - Returns: 剩下的差異，兩邊相同時是空的
    /// - Throws: 讀取失敗，或其他訂單的照片遺失或毀損時丟出 `.fetchFailed(underlying:)`
    func remainingDifferences(
        from snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        orderIDsMissingPhotos: Set<LedgerDifference.Key>
    ) async throws(PersistenceError) -> [LedgerDifference] {
        let damagedPhotos = try await reader.damagedPhotos(in: snapshot)
        guard damagedPhotos.allSatisfy({ orderIDsMissingPhotos.contains($0.orderID) }) else {
            throw .fetchFailed(
                underlying: SharedLedgerError.failed(diagnosticCode: "photoFileDamaged")
            )
        }
        return try await findDifferences(
            between: reader.readLegacyLedger(),
            and: snapshot,
            orderIDsMissingPhotos: orderIDsMissingPhotos
        )
    }
}

// MARK: - Private Method

private extension ReverseAlignment {

    /// 每次寫入最多更新幾筆訂單的照片
    var photoBatchSize: Int { 50 }

    /// 讀出兩邊的內容
    var reader: AlignmentReader {
        AlignmentReader(inspector: inspector, database: database)
    }

    /// SwiftData 的訂單和找出差異時不同
    var legacyLedgerChangedError: PersistenceError {
        .saveFailed(underlying: SharedLedgerError.failed(diagnosticCode: "legacyLedgerChanged"))
    }

    /// 找出兩邊的差異
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 的帳本
    ///   - snapshot: 共用資料庫的快照
    ///   - orderIDsMissingPhotos: 不比對照片的訂單
    /// - Returns: 兩邊的差異
    /// - Throws: 算不出共用資料庫的雜湊或找不出不同的欄位時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func findDifferences(
        between legacy: LegacyLedgerSnapshot,
        and snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        orderIDsMissingPhotos: Set<LedgerDifference.Key>
    ) async throws(PersistenceError) -> [LedgerDifference] {
        do throws(SharedLedgerError) {
            // 帶入毀損的照片會讓那些訂單不在逐筆雜湊內，被當成只有 SwiftData 有而刪除
            let report = try await SharedLedgerError.mapCall {
                try await inspector.object.report(snapshot: snapshot.object, damagedPhotos: [])
            }
            let differences = try LedgerDifference.find(
                legacy: LedgerDifference.Side(legacy: legacy),
                shared: LedgerDifference.Side(shared: snapshot, records: report.records)
            )
            return differences.compactMap { difference in
                guard difference.entity == .order,
                      orderIDsMissingPhotos.contains(difference.key) else {
                    return difference
                }
                return difference.excludingPhotos()
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 在同一次寫入內更新照片以外的差異；沒有差異時不寫入
    ///
    /// - Parameters:
    ///   - differences: 兩邊的差異
    ///   - snapshot: 共用資料庫的快照
    /// - Throws: 有讀不懂的值時丟出 `.fetchFailed(underlying: SharedLedgerError)`；
    ///   寫不進紀錄或 SwiftData 時丟出 `.saveFailed(underlying:)`
    func writeRecords(
        for differences: [LedgerDifference],
        from snapshot: KotlinReference<SharedData.LedgerSnapshot>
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

        try await recordRemovals(in: recordDifferences)
        try await database.write { context throws(PersistenceError) in
            try AlignmentWriter(context: context).apply(plan)
        }
    }

    /// 刪除之前先記下每一筆；訂單與開團記編號，其他種類的鍵含有使用者輸入的內容，只記位置
    ///
    /// - Parameter differences: 照片以外的差異
    /// - Throws: 寫不進去時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func recordRemovals(in differences: [LedgerDifference]) async throws(PersistenceError) {
        let findings = differences.filter { $0.kind == .onlyInLegacy }.map { difference in
            let hasIdentifier = [.order, .campaign].contains(difference.entity)
            return KotlinReference(
                SharedMigration.MigrationFinding(
                    code: MigrationFindingCode.alignmentRemoved.rawValue,
                    entity: difference.entity.rawValue,
                    reference: hasIdentifier ? difference.key.text : "",
                    detail: hasIdentifier ? "" : String(difference.position)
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
            return difference.excludingPhotos() != difference
        }
    }

    /// 分批把照片寫進 SwiftData，一次只從共用資料庫讀出一批
    ///
    /// - Parameters:
    ///   - orderIDs: 要重寫照片的訂單
    ///   - snapshot: 共用資料庫的快照
    /// - Throws: 照片讀不出來或內容不符時丟出 `.fetchFailed(underlying: SharedLedgerError)`；
    ///   寫不進 SwiftData 時丟出 `.saveFailed(underlying:)`
    func writePhotos(
        ofOrders orderIDs: [LedgerDifference.Key],
        from snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) async throws(PersistenceError) {
        for start in stride(from: 0, to: orderIDs.count, by: photoBatchSize) {
            var photosByOrderID: [LedgerDifference.Key: [Data]] = [:]
            for orderID in orderIDs[start...].prefix(photoBatchSize) {
                photosByOrderID[orderID] = try await readSharedPhotos(
                    ofOrder: orderID,
                    in: snapshot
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
    /// - Returns: 依照片順序的內容
    /// - Throws: 照片讀不出來，或和快照不同時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func readSharedPhotos(
        ofOrder orderID: LedgerDifference.Key,
        in snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) async throws(PersistenceError) -> [Data] {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await orderLedger.object.fetchOrderPhotos(orderId: orderID.text)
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
                let expectedHashes = snapshot.object.photoHashes(orderId: orderID.text)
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
