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
            for (index, hashes) in zip(indices, try await readPhotoHashes(ofOrder: id)) {
                snapshot.orders[index].photoHashes = hashes
            }
        }
        return snapshot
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

    /// 讀出編號相同的每一筆訂單的照片雜湊
    ///
    /// - Parameter orderID: 訂單編號
    /// - Returns: 編號的位元組完全相同的訂單各自的照片雜湊，照片依顯示順序
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func readPhotoHashes(
        ofOrder orderID: LedgerDifference.Key
    ) async throws(PersistenceError) -> [[String]] {
        try await database.read { context throws(PersistenceError) -> [[String]] in
            let id = orderID.text
            let descriptor = FetchDescriptor<OrderRecord>(
                predicate: #Predicate { $0.id == id }
            )
            let records = try PersistenceError.mapFetch {
                try context.fetch(descriptor)
            }
            return records
                .filter { LedgerDifference.Key($0.id) == orderID }
                .map { $0.photos.map(\.sha256) }
        }
    }
}
