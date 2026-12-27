//
//  LegacyOrderReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData

/// 讀取 SwiftData 的訂單，只用在切換之前和共用資料庫比對
struct LegacyOrderReader: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - Internal Method

extension LegacyOrderReader {

    /// 讀取全部訂單，依日期由新到舊排序，日期相同時依編號
    ///
    /// - Returns: 不含照片的訂單
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`；
    ///   資料解碼失敗時丟出 `.fetchFailed(underlying: RecordDecodingError)`
    func fetchOrders() async throws(PersistenceError) -> [LedgerOrder] {
        try await database.read { context throws(PersistenceError) in
            var descriptor = FetchDescriptor<OrderRecord>(sortBy: [
                SortDescriptor(\.date, order: .reverse),
                // 預設的字串比較隨語系改變且數字依數值比較，指定位元組順序才和共用模組的讀取順序相同
                SortDescriptor(\.id, comparator: .lexical),
            ])
            descriptor.propertiesToFetch = OrderRecord.propertiesToFetchExcludingPhotos
            let records = try PersistenceError.mapFetch {
                try context.fetch(descriptor)
            }
            return try records.map { record throws(PersistenceError) in
                try record.toDomain(includingPhotos: false)
            }
        }
    }
}
