//
//  LegacyLedgerReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData

/// 讀出 SwiftData 的帳本，照片一次只載入一個訂單編號的
struct LegacyLedgerReader: Sendable {

    // MARK: - Properties

    /// SwiftData 的帳本
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - Internal Method

extension LegacyLedgerReader {

    /// 讀出整份帳本，不讀訂單照片
    ///
    /// - Returns: 整份帳本，訂單的照片雜湊是空的
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func readRows() async throws(PersistenceError) -> LegacyLedgerSnapshot {
        try await database.read { context throws(PersistenceError) in
            try LegacyLedgerSnapshot(context: context)
        }
    }

    /// 讀出整份帳本，訂單帶著每張照片的雜湊
    ///
    /// - Returns: 整份帳本
    /// - Throws: 讀取失敗，或讀取途中訂單被新增或刪除時丟出 `.fetchFailed(underlying:)`
    func readLedger() async throws(PersistenceError) -> LegacyLedgerSnapshot {
        var snapshot = try await readRows()
        var orders: [LegacyOrder] = []
        for id in Set(snapshot.orders.map { LedgerDifference.Key($0.id) }).sorted() {
            // 編號重複的訂單各自帶著自己的照片，所以整筆重新讀出
            orders += try await readOrders(withID: id)
        }
        guard orders.count == snapshot.orders.count else {
            throw .fetchFailed(
                underlying: SharedLedgerError.failed(diagnosticCode: "legacyLedgerChanged")
            )
        }
        snapshot.orders = orders
        return snapshot
    }

    /// 把每張照片的雜湊填進已讀出的帳本，其他內容維持讀出當時的
    ///
    /// - Parameter snapshot: 沒有照片雜湊的帳本；讀出之後才刪除的訂單沒有照片
    /// - Returns: 填好照片雜湊的帳本
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func addingPhotoHashes(
        to snapshot: LegacyLedgerSnapshot
    ) async throws(PersistenceError) -> LegacyLedgerSnapshot {
        var snapshot = snapshot
        let indicesByID = Dictionary(grouping: snapshot.orders.indices) { index in
            LedgerDifference.Key(snapshot.orders[index].id)
        }
        for (id, indices) in indicesByID {
            for (index, order) in zip(indices, try await readOrders(withID: id)) {
                snapshot.orders[index].photoHashes = order.photoHashes
            }
        }
        return snapshot
    }

    /// 讀出編號相同的每一筆訂單，帶著每張照片的雜湊
    ///
    /// - Parameter orderID: 訂單編號
    /// - Returns: 編號的位元組完全相同的訂單，沒有時是空的
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func readOrders(
        withID orderID: LedgerDifference.Key
    ) async throws(PersistenceError) -> [LegacyOrder] {
        try await database.read { context throws(PersistenceError) -> [LegacyOrder] in
            try fetchRecords(ofOrder: orderID, in: context).map { record in
                var order = LegacyOrder(record)
                order.photoHashes = record.photos.map(\.sha256)
                return order
            }
        }
    }

    /// 讀出全部訂單的編號
    ///
    /// - Returns: 不重複的訂單編號
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func readOrderIDs() async throws(PersistenceError) -> Set<LedgerDifference.Key> {
        try await database.read { context throws(PersistenceError) -> Set<LedgerDifference.Key> in
            var descriptor = FetchDescriptor<OrderRecord>()
            descriptor.propertiesToFetch = [\.id]
            let records = try PersistenceError.mapFetch {
                try context.fetch(descriptor)
            }
            return Set(records.map { LedgerDifference.Key($0.id) })
        }
    }

    /// 從一筆訂單找出指定的照片
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - hashes: 要找的照片的 SHA-256
    /// - Returns: 以 SHA-256 為鍵的照片，沒有這筆訂單或照片時是空的
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func readPhotos(
        ofOrder orderID: LedgerDifference.Key,
        matching hashes: Set<String>
    ) async throws(PersistenceError) -> [String: Data] {
        try await database.read { context throws(PersistenceError) -> [String: Data] in
            var photos: [String: Data] = [:]
            for photo in try fetchRecords(ofOrder: orderID, in: context).flatMap(\.photos) {
                let sha256 = photo.sha256
                if hashes.contains(sha256) {
                    photos[sha256] = photo
                }
            }
            return photos
        }
    }

    /// 計算每一種紀錄的筆數，不讀出內容
    ///
    /// - Returns: 每一種紀錄的筆數
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func countRecords() async throws(PersistenceError) -> [DatasetEntity: Int] {
        try await database.read { context throws(PersistenceError) in
            try PersistenceError.mapFetch {
                [
                    .category: try context.fetchCount(FetchDescriptor<CategoryRecord>()),
                    .paymentMethod: try context.fetchCount(FetchDescriptor<PaymentMethodRecord>()),
                    .orderSource: try context.fetchCount(FetchDescriptor<OrderSourceRecord>()),
                    .reconciliationStatus: try context.fetchCount(
                        FetchDescriptor<ReconciliationStatusRecord>()
                    ),
                    .feeItem: try context.fetchCount(FetchDescriptor<FeeItemRecord>()),
                    .campaign: try context.fetchCount(FetchDescriptor<CampaignRecord>()),
                    .campaignReminderLink: try context.fetchCount(
                        FetchDescriptor<CampaignReminderRecord>()
                    ),
                    .order: try context.fetchCount(FetchDescriptor<OrderRecord>()),
                ]
            }
        }
    }
}

// MARK: - Private Method

private extension LegacyLedgerReader {

    /// 讀出編號相同的每一筆訂單紀錄
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - context: 讀取用的 context
    /// - Returns: 編號的位元組完全相同的紀錄
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func fetchRecords(
        ofOrder orderID: LedgerDifference.Key,
        in context: ModelContext
    ) throws(PersistenceError) -> [OrderRecord] {
        let id = orderID.text
        let descriptor = FetchDescriptor<OrderRecord>(
            predicate: #Predicate { $0.id == id }
        )
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        return records.filter { LedgerDifference.Key($0.id) == orderID }
    }
}
