//
//  StoredOrderReader.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import SwiftData

@testable import BuyLedger

/// 讀出測試資料庫裡的訂單
struct StoredOrderReader {

    // MARK: - Properties

    /// 查詢用的 `SwiftData` context
    private let context: ModelContext

    // MARK: - Init

    /// 指定讀寫的對象
    ///
    /// - Parameter context: 查詢用的 `SwiftData` context
    init(context: ModelContext) {
        self.context = context
    }
}

// MARK: - Internal Method

extension StoredOrderReader {

    /// 讀取目前 store 中的訂單識別值
    ///
    /// - Returns: 依 store 回傳的順序排列之訂單識別值
    /// - Throws: 訂單讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    func orderIDs() throws(PersistenceError) -> [String] {
        try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<OrderRecord>()).map(\.id)
        }
    }
}
