//
//  LegacyLedgerSnapshot+PhotoHashes.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import SwiftData

@testable import BuyLedger

// MARK: - Init

extension LegacyLedgerSnapshot {

    /// 讀出資料庫已儲存的完整帳本，訂單帶上照片雜湊
    ///
    /// - Parameter container: 要讀取的資料庫
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    init(includingPhotoHashesIn container: ModelContainer) throws(PersistenceError) {
        // context 不保證留住 container，讀完之前不可釋放
        defer {
            withExtendedLifetime(container) {}
        }
        try self.init(context: ModelContext(container))

        let context = ModelContext(container)
        defer {
            withExtendedLifetime(context) {}
        }
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<OrderRecord>())
        }
        orders = records.map { LegacyOrder(includingPhotoHashes: $0) }
    }
}
