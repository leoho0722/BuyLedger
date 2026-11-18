//
//  NameLookupRecords.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import Foundation
import SwiftData

/// 只有名稱的主檔 (訂單來源、商品類別、對帳狀態) 的記錄讀寫與改名
enum NameLookupRecords {

}

// MARK: - Internal Method

extension NameLookupRecords {

    /// 讀出名稱主檔並依使用者語言排序
    ///
    /// - Parameters:
    ///   - recordType: 要讀取的名稱主檔型別
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Returns: 名稱陣列，沒有資料時為空陣列
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func fetchNames<Record: NameLookupRecordProtocol>(
        _ recordType: Record.Type,
        in context: ModelContext
    ) throws(PersistenceError) -> [String] {
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<Record>())
        }
        return records.map(\.name).sorted { lhs, rhs in
            lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
    }

    /// 去除前後空白後新增主檔名稱，空白或已存在時不新增
    ///
    /// - Parameters:
    ///   - recordType: 要新增的名稱主檔型別
    ///   - rawName: 尚未去除前後空白的名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func addName<Record: NameLookupRecordProtocol>(
        _ recordType: Record.Type,
        rawName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return
        }
        let descriptor = FetchDescriptor<Record>(predicate: Record.matchingName(name))
        let existing = try PersistenceError.mapFetch {
            try context.fetch(descriptor).first
        }
        if existing == nil {
            context.insert(Record(name: name))
        }
    }

    /// 移除名稱相符的全部主檔記錄
    ///
    /// - Parameters:
    ///   - recordType: 要刪除的名稱主檔型別
    ///   - name: 要刪除的名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func removeName<Record: NameLookupRecordProtocol>(
        _ recordType: Record.Type,
        name: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        let descriptor = FetchDescriptor<Record>(predicate: Record.matchingName(name))
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        for record in records {
            context.delete(record)
        }
    }

    /// 在同一次寫入內改名訂單來源主檔與引用它的訂單
    ///
    /// - Parameters:
    ///   - oldName: 原本的名稱
    ///   - newName: 已去除前後空白的新名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func renameOrderSource(
        from oldName: String,
        to newName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        try renameLookup(
            OrderSourceRecord.self,
            from: oldName,
            to: newName,
            in: context
        )
        let descriptor = FetchDescriptor<OrderRecord>(
            predicate: #Predicate { $0.orderSource == oldName }
        )
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        for record in records {
            record.orderSource = newName
        }
    }

    /// 在同一次寫入內改名類別主檔與所有訂單中的類別值
    ///
    /// - Parameters:
    ///   - oldName: 原本的名稱
    ///   - newName: 已去除前後空白的新名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func renameCategory(
        from oldName: String,
        to newName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        try renameLookup(
            CategoryRecord.self,
            from: oldName,
            to: newName,
            in: context
        )
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<OrderRecord>())
        }
        for record in records where record.categories.contains(oldName) {
            record.categories = record.categories.map { $0 == oldName ? newName : $0 }
        }
    }

    /// 在同一次寫入內改名對帳狀態主檔與訂單欄位
    ///
    /// - Parameters:
    ///   - oldName: 原本的名稱
    ///   - newName: 已去除前後空白的新名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func renameReconciliationStatus(
        from oldName: String,
        to newName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        try renameLookup(
            ReconciliationStatusRecord.self,
            from: oldName,
            to: newName,
            in: context
        )
        let descriptor = FetchDescriptor<OrderRecord>(
            predicate: #Predicate { $0.reconciliationStatus == oldName }
        )
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        for record in records {
            record.reconciliationStatus = newName
        }
    }
}

// MARK: - Private Method

private extension NameLookupRecords {

    /// 改名只有名稱的主檔，目標已存在時只移除來源記錄
    ///
    /// - Parameters:
    ///   - recordType: 要改名的主檔記錄型別
    ///   - oldName: 原本的名稱
    ///   - newName: 新名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func renameLookup<Record: NameLookupRecordProtocol>(
        _ recordType: Record.Type,
        from oldName: String,
        to newName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        let oldDescriptor = FetchDescriptor<Record>(predicate: Record.matchingName(oldName))
        let oldRecords = try PersistenceError.mapFetch {
            try context.fetch(oldDescriptor)
        }
        for record in oldRecords {
            context.delete(record)
        }

        let newDescriptor = FetchDescriptor<Record>(predicate: Record.matchingName(newName))
        let existing = try PersistenceError.mapFetch {
            try context.fetch(newDescriptor).first
        }
        guard existing == nil else {
            return
        }
        context.insert(Record(name: newName))
    }
}
