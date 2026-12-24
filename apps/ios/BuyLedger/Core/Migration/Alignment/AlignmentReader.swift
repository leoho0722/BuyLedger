//
//  AlignmentReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import Foundation
import SwiftData

/// 讀出補照片與對齊要比較的內容，兩個資料庫都只讀取
struct AlignmentReader: Sendable {

    // MARK: - Properties

    /// 檢查共用資料庫的照片
    let inspector: KotlinReference<SharedData.LedgerInspector>

    /// SwiftData 的帳本
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - Nested Types

extension AlignmentReader {

    /// 共用資料庫遺失或毀損的一張照片
    struct DamagedPhoto: Equatable, Sendable {

        /// 使用這張照片的訂單編號
        let orderID: LedgerDifference.Key

        /// 照片應有的 SHA-256
        let sha256: String
    }
}

// MARK: - Internal Method

extension AlignmentReader {

    /// 讀過每張照片的內容，找出共用資料庫遺失或毀損的照片
    ///
    /// - Parameter snapshot: 共用資料庫的快照
    /// - Returns: 每筆訂單遺失或毀損的照片
    /// - Throws: 沒有檢查完時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func damagedPhotos(
        in snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) async throws(PersistenceError) -> [DamagedPhoto] {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await inspector.object.checkPhotos(snapshot: snapshot.object, check: .CONTENT)
            }
            switch result.sealedType() {
            case .checked(let result):
                return result.value.damagedPhotos.map { photo in
                    DamagedPhoto(
                        orderID: LedgerDifference.Key(photo.orderId),
                        sha256: photo.sha256
                    )
                }

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 讀出 SwiftData 的整份帳本，訂單帶著每張照片的雜湊；一次只載入一個訂單編號的照片
    ///
    /// - Returns: 整份帳本
    /// - Throws: 讀取失敗，或讀取途中訂單被新增或刪除時丟出 `.fetchFailed(underlying:)`
    func readLegacyLedger() async throws(PersistenceError) -> LegacyLedgerSnapshot {
        var snapshot = try await database.read { context throws(PersistenceError) in
            try LegacyLedgerSnapshot(context: context)
        }
        var orders: [LegacyOrder] = []
        for id in Set(snapshot.orders.map { LedgerDifference.Key($0.id) }).sorted() {
            // 編號重複的訂單各自帶著自己的照片，所以整筆重新讀出
            orders += try await database.read { context throws(PersistenceError) -> [LegacyOrder] in
                try fetchRecords(ofOrder: id, in: context).map { record in
                    var order = LegacyOrder(record)
                    order.photoHashes = record.photos.map(\.sha256)
                    return order
                }
            }
        }
        guard orders.count == snapshot.orders.count else {
            throw .fetchFailed(
                underlying: SharedLedgerError.failed(diagnosticCode: "legacyLedgerChanged")
            )
        }
        snapshot.orders = orders
        return snapshot
    }

    /// 讀出 SwiftData 全部訂單的編號
    ///
    /// - Returns: 不重複的訂單編號
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func readLegacyOrderIDs() async throws(PersistenceError) -> Set<LedgerDifference.Key> {
        try await database.read { context throws(PersistenceError) -> Set<LedgerDifference.Key> in
            var descriptor = FetchDescriptor<OrderRecord>()
            descriptor.propertiesToFetch = [\.id]
            let records = try PersistenceError.mapFetch {
                try context.fetch(descriptor)
            }
            return Set(records.map { LedgerDifference.Key($0.id) })
        }
    }

    /// 從 SwiftData 的一筆訂單找出指定的照片
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - hashes: 要找的照片的 SHA-256
    /// - Returns: 以 SHA-256 為鍵的照片，沒有這筆訂單或照片時是空的
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func readLegacyPhotos(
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
}

// MARK: - Private Method

private extension AlignmentReader {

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
