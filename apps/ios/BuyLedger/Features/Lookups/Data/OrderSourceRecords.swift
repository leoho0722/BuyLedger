//
//  OrderSourceRecords.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData

/// 訂單來源設定的讀寫與連動，以及 record 與 domain 值的轉換，由 `LookupService.swiftData(database:)` 呼叫
enum OrderSourceRecords {

}

// MARK: - Internal Method

extension OrderSourceRecords {

    /// 讀出全部訂單來源與各自的費用、接受的付款方式，依名稱排序
    ///
    /// - Parameter context: 本次讀取使用的資料庫 `context`
    /// - Returns: 訂單來源陣列，沒有資料時為空陣列
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func fetchOrderSourceInfos(
        in context: ModelContext
    ) throws(PersistenceError) -> [OrderSourceInfo] {
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<OrderSourceRecord>())
        }
        return records
            .map(orderSourceInfo)
            .sorted { lhs, rhs in
                LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name)
            }
    }

    /// 以編輯後的費用與接受的付款方式整份覆寫訂單來源，名稱可以同時改變
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的訂單來源名稱
    ///   - edited: 編輯後的訂單來源與整份設定，名稱已正規化且非空白
    ///   - onCollision: 新名稱與另一個訂單來源撞名時的處理方式
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Returns: 寫入成功時帶同一筆交易結尾讀出的完整目錄，被拒絕時帶原因，且不寫入任何資料
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    /// - Note: 設定不符不變式時拒絕，不寫入
    /// - Note: 資料表沒有唯一性約束，名稱相符的每一筆記錄都處理，不刪除重複記錄
    /// - Note: 名稱改變時全部就地改名並套用設定，訂單的訂單來源改引用新名稱
    /// - Note: 新名稱已被另一個訂單來源使用時依撞名處理方式拒絕或合併
    /// - Note: 合併時被改名那筆的設定取送出的值，合併基準取新名稱第一筆，結果寫進新名稱的每一筆記錄
    /// - Note: 合併後被改名的記錄全部刪除；沒有任何相符的記錄時以編輯後的設定新建一筆
    /// - Note: 拒絕都發生在第一個寫入之前
    static func updateOrderSource(
        originalName: String,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
        in context: ModelContext
    ) throws(PersistenceError) -> OrderSourceWriteOutcome {
        let newName = edited.name
        let feeItems = try FeeItemRecords.fetchFeeItems(in: context)
        let paymentMethods = try PaymentMethodRecords.fetchPaymentMethodInfos(in: context)
        if let rejection = configurationRejection(
            of: edited,
            feeItems: feeItems,
            paymentMethods: paymentMethods
        ) {
            return rejection
        }
        if newName == originalName {
            try overwriteRecords(named: originalName, with: edited, in: context)
            return .written(try LookupCatalogRecords.completeCatalog(in: context))
        }

        let existingRecords = try fetchRecords(named: newName, in: context)
        if let firstExisting = existingRecords.first {
            guard onCollision == .merge else {
                return .rejected(.nameAlreadyUsed)
            }
            let merged = orderSourceInfo(from: firstExisting).merging(edited)
            if let rejection = configurationRejection(
                of: merged,
                feeItems: feeItems,
                paymentMethods: paymentMethods
            ) {
                return rejection
            }
            for record in existingRecords {
                apply(merged, to: record)
            }
            for record in try fetchRecords(named: originalName, in: context) {
                context.delete(record)
            }
        } else {
            try overwriteRecords(named: originalName, with: edited, in: context)
        }
        try NameLookupRecords.renameOrderSourceReferences(
            from: originalName,
            to: newName,
            in: context
        )
        return .written(try LookupCatalogRecords.completeCatalog(in: context))
    }

    /// 把所有訂單來源接受清單裡的付款方式名稱改成新名稱，接受清單因此出現兩筆同名時保留既有名稱那筆與它的費用，沒有接受該付款方式的訂單來源不動
    ///
    /// - Parameters:
    ///   - oldName: 被改名的付款方式舊名稱
    ///   - newName: 付款方式的新名稱，接受清單可能已有
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func renamePaymentMethodReference(
        from oldName: String,
        to newName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        try rewriteConfigurations(in: context) {
            $0.renamingPaymentMethod(from: oldName, to: newName)
        }
    }

    /// 從所有訂單來源的接受清單移除付款方式，連同它底下的費用一併移除，沒有接受該付款方式的訂單來源不動
    ///
    /// - Parameters:
    ///   - name: 被刪除的付款方式名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func removePaymentMethodReference(
        named name: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        try rewriteConfigurations(in: context) {
            $0.removingPaymentMethod(named: name)
        }
    }

    /// 把所有訂單來源設定裡引用的費用項目名稱改成新名稱，沒有引用的訂單來源不動
    ///
    /// - Parameters:
    ///   - oldName: 被改名的費用項目舊名稱
    ///   - newName: 費用項目的新名稱，可能已有引用 (改名合併)
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func renameFeeItemReference(
        from oldName: String,
        to newName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        try rewriteConfigurations(in: context) {
            $0.renamingFeeItem(from: oldName, to: newName)
        }
    }

    /// 從所有訂單來源設定移除對費用項目的引用，接受的付款方式本身保留，沒有引用的訂單來源不動
    ///
    /// - Parameters:
    ///   - name: 被刪除的費用項目名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func removeFeeItemReference(
        named name: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        try rewriteConfigurations(in: context) {
            $0.removingFeeItem(named: name)
        }
    }

    /// 把付款方式加進訂單來源的接受清單，費用為空；名稱相符的每一筆記錄都處理，已在清單內的記錄不動，沒有任何相符的記錄時新建一筆並加入
    ///
    /// - Parameters:
    ///   - paymentMethodName: 要接受的付款方式名稱，空白時不寫入
    ///   - orderSourceName: 訂單來源名稱，空白時不寫入
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func addAcceptedPaymentMethod(
        _ paymentMethodName: String,
        toOrderSource orderSourceName: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        let methodName = paymentMethodName.trimmingCharacters(in: .whitespacesAndNewlines)
        let sourceName = orderSourceName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !methodName.isEmpty, !sourceName.isEmpty else {
            return
        }
        var records = try fetchRecords(named: sourceName, in: context)
        if records.isEmpty {
            let created = OrderSourceRecord(name: sourceName)
            context.insert(created)
            records = [created]
        }
        for record in records {
            let isAlreadyAccepted = record.acceptedPaymentMethods.contains {
                $0.paymentMethodName == methodName
            }
            guard !isAlreadyAccepted else {
                continue
            }
            record.acceptedPaymentMethods += [
                PersistedAcceptedPaymentMethod(paymentMethodName: methodName, fees: []),
            ]
        }
    }
}

// MARK: - Private Method

private extension OrderSourceRecords {

    /// 把訂單來源記錄轉成 domain 值
    ///
    /// - Parameter record: 訂單來源記錄
    /// - Returns: 對應的訂單來源與其設定
    static func orderSourceInfo(from record: OrderSourceRecord) -> OrderSourceInfo {
        OrderSourceInfo(
            name: record.name,
            fees: record.fees.map {
                FeeItemValue(feeItemName: $0.feeItemName, value: $0.value)
            },
            acceptedPaymentMethods: record.acceptedPaymentMethods.map {
                AcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: $0.fees.map {
                        FeeItemValue(feeItemName: $0.feeItemName, value: $0.value)
                    }
                )
            }
        )
    }

    /// 檢查訂單來源的整份設定是否符合不變式，不符合時給出拒絕結果
    ///
    /// - Parameters:
    ///   - orderSource: 要檢查的訂單來源與整份設定
    ///   - feeItems: 主檔目前的費用項目
    ///   - paymentMethods: 主檔目前的付款方式
    /// - Returns: 設定不符不變式時為拒絕結果；符合時為 `nil`
    static func configurationRejection(
        of orderSource: OrderSourceInfo,
        feeItems: [FeeItemInfo],
        paymentMethods: [PaymentMethodInfo]
    ) -> OrderSourceWriteOutcome? {
        guard let violation = OrderSourceConfigurationRules.violation(
            of: orderSource,
            feeItems: feeItems,
            paymentMethods: paymentMethods
        ) else {
            return nil
        }
        return .rejected(.invalidConfiguration(violation))
    }

    /// 把名稱相符的每一筆記錄改成送出的名稱與整份設定，沒有相符的記錄時新建一筆
    ///
    /// - Parameters:
    ///   - name: 要覆寫的記錄目前的名稱
    ///   - info: 要寫入的訂單來源名稱與整份設定
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func overwriteRecords(
        named name: String,
        with info: OrderSourceInfo,
        in context: ModelContext
    ) throws(PersistenceError) {
        let records = try fetchRecords(named: name, in: context)
        if records.isEmpty {
            let record = OrderSourceRecord(name: info.name)
            apply(info, to: record)
            context.insert(record)
        }
        for record in records {
            record.name = info.name
            apply(info, to: record)
        }
    }

    /// 讀出名稱相符的訂單來源記錄
    ///
    /// - Parameters:
    ///   - name: 訂單來源名稱
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Returns: 名稱相符的記錄，沒有時為空陣列
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func fetchRecords(
        named name: String,
        in context: ModelContext
    ) throws(PersistenceError) -> [OrderSourceRecord] {
        let descriptor = FetchDescriptor<OrderSourceRecord>(
            predicate: OrderSourceRecord.matchingName(name)
        )
        return try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
    }

    /// 把訂單來源的整份設定寫進記錄，名稱不動
    ///
    /// - Parameters:
    ///   - info: 要寫入的訂單來源與整份設定
    ///   - record: 要覆寫設定的記錄
    static func apply(_ info: OrderSourceInfo, to record: OrderSourceRecord) {
        record.fees = info.fees.map {
            PersistedFeeItemValue(feeItemName: $0.feeItemName, value: $0.value)
        }
        record.acceptedPaymentMethods = info.acceptedPaymentMethods
            .map {
                PersistedAcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: $0.fees.map {
                        PersistedFeeItemValue(feeItemName: $0.feeItemName, value: $0.value)
                    }
                )
            }
    }

    /// 以改寫規則逐個改寫訂單來源設定，只對設定有變的記錄寫入
    ///
    /// - Parameters:
    ///   - context: 本次寫入使用的資料庫 `context`
    ///   - rewrite: 輸入訂單來源與其設定、回傳改寫後設定的規則
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func rewriteConfigurations(
        in context: ModelContext,
        using rewrite: (OrderSourceInfo) -> OrderSourceInfo
    ) throws(PersistenceError) {
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<OrderSourceRecord>())
        }
        for record in records {
            let current = orderSourceInfo(from: record)
            let rewritten = rewrite(current)
            if rewritten != current {
                apply(rewritten, to: record)
            }
        }
    }
}
