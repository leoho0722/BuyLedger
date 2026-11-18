//
//  LookupRecordDispatch.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import OSLog
import SwiftData

/// 依主檔種類把讀取、新增、刪除與改名分派到對應的記錄操作
enum LookupRecordDispatch {

}

// MARK: - Internal Method

extension LookupRecordDispatch {

    /// 單次讀出完整目錄，讀取失敗的種類記入 `failedKinds` 並留空，其餘種類照常讀出
    ///
    /// - Parameter context: 本次讀取使用的資料庫 `context`
    /// - Returns: 讀出的目錄與讀取失敗的種類
    static func readCatalog(in context: ModelContext) -> LookupCatalogReadResult {
        var catalog = LookupCatalog()
        var failedKinds: Set<LookupCatalogKind> = []
        for kind in LookupCatalogKind.allCases {
            do {
                try readItems(kind, into: &catalog, in: context)
            } catch {
                failedKinds.insert(kind)
            }
        }
        if !failedKinds.isEmpty {
            AppLogger.persistence.warning("主檔讀取失敗，保留既有目錄")
        }
        return LookupCatalogReadResult(catalog: catalog, failedKinds: failedKinds)
    }

    /// 讀出完整目錄，任一種類讀取失敗就丟錯，供寫入交易結尾整份採用
    ///
    /// - Parameter context: 本次寫入使用的資料庫 `context`
    /// - Returns: 四種主檔都讀出的完整目錄
    /// - Throws: 任一種類讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func completeCatalog(
        in context: ModelContext
    ) throws(PersistenceError) -> LookupCatalog {
        var catalog = LookupCatalog()
        for kind in LookupCatalogKind.allCases {
            try readItems(kind, into: &catalog, in: context)
        }
        return catalog
    }

    /// 依主檔種類新增名稱，付款方式使用指定旗標
    ///
    /// - Parameters:
    ///   - kind: 要新增的主檔種類
    ///   - addition: 名稱與付款方式旗標
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func addItem(
        _ kind: LookupKind,
        addition: LookupItemAddition,
        in context: ModelContext
    ) throws(PersistenceError) {
        switch kind {
        case .orderSource:
            try NameLookupRecords.addName(
                OrderSourceRecord.self,
                rawName: addition.name,
                in: context
            )

        case .category:
            try NameLookupRecords.addName(CategoryRecord.self, rawName: addition.name, in: context)

        case .paymentMethod:
            try PaymentMethodRecords.addPaymentMethod(
                rawName: addition.name,
                flags: addition.flags,
                in: context
            )

        case .reconciliationStatus:
            try NameLookupRecords.addName(
                ReconciliationStatusRecord.self,
                rawName: addition.name,
                in: context
            )
        }
    }

    /// 依主檔種類移除符合名稱的全部記錄
    ///
    /// - Parameters:
    ///   - kind: 要刪除的主檔種類
    ///   - name: 要刪除的名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func removeItem(
        _ kind: LookupKind,
        name: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        switch kind {
        case .orderSource:
            try NameLookupRecords.removeName(OrderSourceRecord.self, name: name, in: context)

        case .category:
            try NameLookupRecords.removeName(CategoryRecord.self, name: name, in: context)

        case .paymentMethod:
            try PaymentMethodRecords.removePaymentMethod(name: name, in: context)

        case .reconciliationStatus:
            try NameLookupRecords.removeName(
                ReconciliationStatusRecord.self,
                name: name,
                in: context
            )
        }
    }

    /// 依種類在同一次寫入內改名主檔與引用訂單
    ///
    /// - Parameters:
    ///   - kind: 要改名的主檔種類
    ///   - oldName: 原本的名稱
    ///   - newName: 已去除前後空白的新名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func renameItem(
        _ kind: LookupKind,
        from oldName: String,
        to newName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        switch kind {
        case .orderSource:
            try NameLookupRecords.renameOrderSource(from: oldName, to: newName, in: context)

        case .category:
            try NameLookupRecords.renameCategory(from: oldName, to: newName, in: context)

        case .paymentMethod:
            try PaymentMethodRecords.renamePaymentMethod(from: oldName, to: newName, in: context)

        case .reconciliationStatus:
            try NameLookupRecords.renameReconciliationStatus(
                from: oldName,
                to: newName,
                in: context
            )
        }
    }
}

// MARK: - Private Method

private extension LookupRecordDispatch {

    /// 依主檔種類讀出項目，放進目錄對應的欄位
    ///
    /// - Parameters:
    ///   - kind: 要讀取的主檔種類
    ///   - catalog: 接收讀出結果的目錄，只更新該種類的欄位
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func readItems(
        _ kind: LookupCatalogKind,
        into catalog: inout LookupCatalog,
        in context: ModelContext
    ) throws(PersistenceError) {
        switch kind {
        case .orderSource:
            catalog.orderSources = try NameLookupRecords.fetchNames(
                OrderSourceRecord.self,
                in: context
            )

        case .category:
            catalog.categories = try NameLookupRecords.fetchNames(CategoryRecord.self, in: context)

        case .paymentMethod:
            catalog.paymentMethods = try PaymentMethodRecords.fetchPaymentMethodInfos(in: context)

        case .reconciliationStatus:
            catalog.reconciliationStatuses = try NameLookupRecords.fetchNames(
                ReconciliationStatusRecord.self,
                in: context
            )
        }
    }
}
