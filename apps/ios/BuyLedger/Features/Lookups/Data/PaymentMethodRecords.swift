//
//  PaymentMethodRecords.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import Foundation
import SwiftData

/// 付款方式主檔記錄的讀寫、旗標合併，以及編輯時對引用訂單的重算
enum PaymentMethodRecords {

}

// MARK: - Internal Method

extension PaymentMethodRecords {

    /// 讀出全部付款方式資訊並依使用者語言排序
    ///
    /// - Parameter context: 本次讀取使用的資料庫 `context`
    /// - Returns: 付款方式資訊陣列，沒有資料時為空陣列
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func fetchPaymentMethodInfos(
        in context: ModelContext
    ) throws(PersistenceError) -> [PaymentMethodInfo] {
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<PaymentMethodRecord>())
        }
        return records
            .map { PaymentMethodInfo(name: $0.name, flags: $0.flags) }
            .sorted { lhs, rhs in
                lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
    }

    /// 寫入或更新付款方式，覆寫同名記錄的全部旗標
    ///
    /// - Parameters:
    ///   - rawName: 尚未去除前後空白的名稱
    ///   - flags: 付款方式分類旗標
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func addPaymentMethod(
        rawName: String,
        flags: PaymentMethodFlags,
        in context: ModelContext
    ) throws(PersistenceError) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return
        }
        try upsert(name: name, flags: flags, in: context)
    }

    /// 刪除符合名稱的全部付款方式記錄
    ///
    /// - Parameters:
    ///   - name: 要刪除的名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func removePaymentMethod(
        name: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        let descriptor = FetchDescriptor<PaymentMethodRecord>(
            predicate: #Predicate { $0.name == name }
        )
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        for record in records {
            context.delete(record)
        }
    }

    /// 在同一次寫入內改名付款方式並合併主檔旗標
    ///
    /// - Parameters:
    ///   - oldName: 原本的名稱
    ///   - newName: 已去除前後空白的新名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func renamePaymentMethod(
        from oldName: String,
        to newName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        let oldDescriptor = FetchDescriptor<PaymentMethodRecord>(
            predicate: #Predicate { $0.name == oldName }
        )
        let oldRecords = try PersistenceError.mapFetch {
            try context.fetch(oldDescriptor)
        }
        let mergedFlags = oldRecords.reduce(PaymentMethodFlags.none) { merged, record in
            merged.merging(record.flags)
        }
        for record in oldRecords {
            context.delete(record)
        }

        let newDescriptor = FetchDescriptor<PaymentMethodRecord>(
            predicate: #Predicate { $0.name == newName }
        )
        let existing = try PersistenceError.mapFetch {
            try context.fetch(newDescriptor).first
        }
        if let existing {
            existing.flags = existing.flags.merging(mergedFlags)
        } else {
            let record = PaymentMethodRecord(name: newName)
            record.flags = mergedFlags
            context.insert(record)
        }

        let orderDescriptor = FetchDescriptor<OrderRecord>(
            predicate: #Predicate { $0.paymentMethod == oldName }
        )
        let orderRecords = try PersistenceError.mapFetch {
            try context.fetch(orderDescriptor)
        }
        for record in orderRecords {
            record.paymentMethod = newName
        }
    }

    /// 計算資料庫內使用指定付款方式的訂單數量
    ///
    /// - Parameters:
    ///   - paymentMethod: 要查詢的付款方式名稱
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Returns: 名稱相符的訂單筆數
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func countOrders(
        paymentMethod: String,
        in context: ModelContext
    ) throws(PersistenceError) -> Int {
        let descriptor = FetchDescriptor<OrderRecord>(
            predicate: #Predicate { $0.paymentMethod == paymentMethod }
        )
        return try PersistenceError.mapFetch {
            try context.fetchCount(descriptor)
        }
    }

    /// 在同一次寫入內覆寫付款方式主檔，重算當下引用原名稱的訂單
    ///
    /// - Parameters:
    ///   - oldName: 原付款方式名稱
    ///   - newName: 已去除前後空白的新名稱
    ///   - flags: 要覆寫的付款方式旗標
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Returns: 寫回的訂單，不包含照片
    /// - Throws: 查詢或訂單轉換失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func applyPaymentMethodEdit(
        from oldName: String,
        to newName: String,
        flags: PaymentMethodFlags,
        in context: ModelContext
    ) throws(PersistenceError) -> [LedgerOrder] {
        guard !newName.isEmpty else {
            return []
        }
        if oldName != newName {
            try removePaymentMethod(name: oldName, in: context)
        }
        try upsert(name: newName, flags: flags, in: context)

        let descriptor = FetchDescriptor<OrderRecord>(
            predicate: #Predicate { $0.paymentMethod == oldName }
        )
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        var updatedOrders: [LedgerOrder] = []
        for record in records {
            let order = try record.toDomain(includingPhotos: false)
                .renamingPaymentMethod(to: newName)
                .applyingPaymentMethodFlags(flags)
            record.apply(order)
            updatedOrders.append(order)
        }
        return updatedOrders
    }
}

// MARK: - Private Method

private extension PaymentMethodRecords {

    /// 依指定旗標新增付款方式，或更新同名記錄
    ///
    /// - Parameters:
    ///   - name: 已去除前後空白的付款方式名稱
    ///   - flags: 要寫入的付款方式旗標
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func upsert(
        name: String,
        flags: PaymentMethodFlags,
        in context: ModelContext
    ) throws(PersistenceError) {
        let descriptor = FetchDescriptor<PaymentMethodRecord>(
            predicate: #Predicate { $0.name == name }
        )
        let existing = try PersistenceError.mapFetch {
            try context.fetch(descriptor).first
        }
        if let existing {
            existing.flags = flags
        } else {
            let record = PaymentMethodRecord(name: name)
            record.flags = flags
            context.insert(record)
        }
    }
}
