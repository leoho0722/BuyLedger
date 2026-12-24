//
//  SwiftDataCurrencyCache.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData

/// 存在 SwiftData 的幣別快取
struct SwiftDataCurrencyCache {

    // MARK: - Properties

    /// 讀寫快取的資料庫
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - CurrencyCacheProtocol

extension SwiftDataCurrencyCache: CurrencyCacheProtocol {

    /// 讀取整份快取
    ///
    /// - Returns: 幣別代碼與最晚的更新時間
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func fetch() async throws(PersistenceError) -> CurrencyCacheContent {
        try await database.read { context throws(PersistenceError) in
            let records = try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<CurrencyMetadataRecord>())
            }
            return CurrencyCacheContent(
                codes: records.map(\.code),
                updatedAt: records.map(\.lastUpdated).max()
            )
        }
    }

    /// 取代整份快取，失敗時保留原本的內容
    ///
    /// - Parameters:
    ///   - codes: 幣別代碼
    ///   - updatedAt: 更新的時間
    /// - Throws: 讀取既有快取失敗時丟出 `.fetchFailed(underlying:)`，儲存失敗時丟出
    ///   `.saveFailed(underlying:)`
    func replaceAll(_ codes: [String], updatedAt: Date) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            let records = try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<CurrencyMetadataRecord>())
            }
            for record in records {
                context.delete(record)
            }
            for code in codes {
                context.insert(CurrencyMetadataRecord(code: code, lastUpdated: updatedAt))
            }
        }
    }
}
