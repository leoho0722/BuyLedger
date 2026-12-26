//
//  FeeItemRecords.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData

/// 費用項目主檔的讀寫與 record、domain 值的轉換，由 `LookupService.swiftData(database:)` 呼叫
enum FeeItemRecords {

}

// MARK: - Internal Method

extension FeeItemRecords {

    /// 讀出全部費用項目並依名稱排序
    ///
    /// - Parameter context: 本次讀取使用的資料庫 `context`
    /// - Returns: 費用項目陣列，沒有資料時為空陣列
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`；原始字串轉不回列舉時
    ///   丟出帶 `RecordDecodingError` 的 `.fetchFailed(underlying:)`
    static func fetchFeeItems(in context: ModelContext) throws(PersistenceError) -> [FeeItemInfo] {
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<FeeItemRecord>())
        }
        let feeItems = try records.map { record throws(PersistenceError) in
            try feeItemInfo(from: record)
        }
        return feeItems.sorted { lhs, rhs in
            LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name)
        }
    }

    /// 新增費用項目；名稱已被使用時拒絕，不寫入
    ///
    /// - Parameters:
    ///   - feeItem: 要新增的費用項目，名稱已去除前後空白且值已通過檢查
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Returns: 寫入成功時帶交易結尾讀出的完整目錄；名稱已被使用時帶 `.nameAlreadyUsed`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func addFeeItem(
        _ feeItem: FeeItemInfo,
        in context: ModelContext
    ) throws(PersistenceError) -> FeeItemWriteOutcome {
        guard try fetchRecords(named: feeItem.name, in: context).isEmpty else {
            return .rejected(.nameAlreadyUsed)
        }
        insertRecord(for: feeItem, in: context)
        let catalog = try LookupCatalogRecords.completeCatalog(in: context)
        return .written(FeeItemWriteResult(catalog: catalog, affectedOrders: []))
    }

    /// 以編輯後的設定寫入費用項目並允許改名
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的費用項目名稱
    ///   - edited: 編輯後的費用項目，名稱已去除前後空白且值已通過檢查
    ///   - onCollision: 新名稱與另一個費用項目撞名時的處理方式
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Returns: 寫入成功時帶交易結尾的完整目錄與受影響訂單；被拒絕時帶原因且不寫入資料
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    /// - Note: 名稱不變時覆寫設定；被訂單來源設定引用時不能改計算方式
    /// - Note: 名稱改變時會連動改寫訂單來源設定與訂單費用清單
    /// - Note: 新名稱已被使用時依撞名處理方式拒絕或合併，記錄不存在時則新建
    /// - Note: 拒絕都發生在第一個寫入之前
    static func updateFeeItem(
        originalName: String,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
        in context: ModelContext
    ) throws(PersistenceError) -> FeeItemWriteOutcome {
        /// 把編輯後的計算設定寫進記錄，名稱不動
        ///
        /// - Parameter record: 要覆寫設定的記錄
        func apply(to record: FeeItemRecord) {
            record.calculation = edited.calculation.rawValue
            record.rateBase = edited.rateBase.rawValue
            record.rounding = edited.rounding.rawValue
            record.defaultValue = edited.defaultValue
            record.appliesToNewOrders = edited.appliesToNewOrders
        }

        /// 覆寫與編輯後名稱相同的記錄；不存在時以編輯後的費用項目新建
        ///
        /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
        func overwriteRecord() throws(PersistenceError) {
            if let record = try fetchRecords(named: edited.name, in: context).first {
                apply(to: record)
            } else {
                insertRecord(for: edited, in: context)
            }
        }

        let feeItems = try fetchFeeItems(in: context)
        let orderSources = try OrderSourceRecords.fetchOrderSourceInfos(in: context)
        let original = feeItems.first { $0.name == originalName }
        if let original {
            let blocking = FeeItemRules.orderSourcesBlockingCalculationChange(
                from: original,
                to: edited,
                in: orderSources
            )
            guard blocking.isEmpty else {
                return .rejected(.calculationLocked(referencingOrderSources: blocking))
            }
        }
        if edited.name == originalName {
            try overwriteRecord()
            let catalog = try LookupCatalogRecords.completeCatalog(in: context)
            return .written(FeeItemWriteResult(catalog: catalog, affectedOrders: []))
        }

        let existing = feeItems.first { $0.name == edited.name }
        if let existing {
            guard onCollision != .refuse else {
                return .rejected(.nameAlreadyUsed)
            }
            let blockers = FeeItemRules.mergeBlockers(
                renamed: original ?? edited,
                edited: edited,
                existing: existing,
                in: orderSources
            )
            guard blockers.isEmpty else {
                return .rejected(.calculationLocked(referencingOrderSources: blockers))
            }
            for record in try fetchRecords(named: originalName, in: context) {
                context.delete(record)
            }
            if onCollision == .mergeUsingEdited {
                try overwriteRecord()
            }
        } else {
            let records = try fetchRecords(named: originalName, in: context)
            if records.isEmpty {
                insertRecord(for: edited, in: context)
            }
            for record in records {
                record.name = edited.name
                apply(to: record)
            }
        }
        try OrderSourceRecords.renameFeeItemReference(
            from: originalName,
            to: edited.name,
            in: context
        )

        // 訂單費用清單改名並合併同名費用，不讀取照片
        var descriptor = FetchDescriptor<OrderRecord>()
        descriptor.propertiesToFetch = OrderRecord.propertiesToFetchExcludingPhotos
        let orderRecords = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        var affectedOrders: [LedgerOrder] = []
        for record in orderRecords where record.feeEntries.contains(
            where: { $0.name == originalName }
        ) {
            let order = try record.toDomain(includingPhotos: false)
            let rewritten = order.renamingFeeItem(from: originalName, to: edited.name)
            record.replaceFeeEntries(with: rewritten.feeEntries)
            affectedOrders.append(rewritten)
        }
        let catalog = try LookupCatalogRecords.completeCatalog(in: context)
        return .written(FeeItemWriteResult(catalog: catalog, affectedOrders: affectedOrders))
    }

    /// 刪除符合名稱的費用項目記錄並移除訂單來源設定引用，既有訂單的費用快照與不存在的記錄不變
    ///
    /// - Parameters:
    ///   - name: 要刪除的費用項目名稱
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func removeFeeItem(
        named name: String,
        in context: ModelContext
    ) throws(PersistenceError) {
        for record in try fetchRecords(named: name, in: context) {
            context.delete(record)
        }
        try OrderSourceRecords.removeFeeItemReference(named: name, in: context)
    }
}

// MARK: - Private Method

private extension FeeItemRecords {

    /// 把費用項目記錄轉成 domain 值；原始字串轉不回列舉時丟出錯誤，不靜默略過
    ///
    /// - Parameter record: 費用項目記錄
    /// - Returns: 對應的費用項目
    /// - Throws: 費用列舉原始字串無法解析時，丟出帶 `RecordDecodingError` 的
    ///   `.fetchFailed(underlying:)`
    static func feeItemInfo(from record: FeeItemRecord) throws(PersistenceError) -> FeeItemInfo {
        guard let calculation = FeeCalculation(rawValue: record.calculation) else {
            throw decodingError(for: record, field: "calculation", rawValue: record.calculation)
        }
        guard let rateBase = FeeRateBase(rawValue: record.rateBase) else {
            throw decodingError(for: record, field: "rateBase", rawValue: record.rateBase)
        }
        guard let rounding = FeeRounding(rawValue: record.rounding) else {
            throw decodingError(for: record, field: "rounding", rawValue: record.rounding)
        }
        return FeeItemInfo(
            name: record.name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            defaultValue: record.defaultValue,
            appliesToNewOrders: record.appliesToNewOrders
        )
    }

    /// 組出費用項目原始字串無法解析的錯誤
    ///
    /// - Parameters:
    ///   - record: 無法轉換的費用項目記錄
    ///   - field: 無法解析的欄位名稱
    ///   - rawValue: 無法解析的原始字串
    /// - Returns: 帶 `RecordDecodingError` 診斷欄位的讀取失敗
    static func decodingError(
        for record: FeeItemRecord,
        field: String,
        rawValue: String
    ) -> PersistenceError {
        .fetchFailed(
            underlying: RecordDecodingError(
                entity: "FeeItemRecord",
                identifier: record.name,
                field: field,
                rawValue: rawValue
            )
        )
    }

    /// 讀出名稱相符的費用項目記錄
    ///
    /// - Parameters:
    ///   - name: 要比對的費用項目名稱
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Returns: 名稱相符的記錄，沒有時為空陣列
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func fetchRecords(
        named name: String,
        in context: ModelContext
    ) throws(PersistenceError) -> [FeeItemRecord] {
        let descriptor = FetchDescriptor<FeeItemRecord>(predicate: #Predicate { $0.name == name })
        return try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
    }

    /// 依費用項目新增記錄，不檢查名稱是否已存在，呼叫端先判斷
    ///
    /// - Parameters:
    ///   - feeItem: 要新增的費用項目
    ///   - context: 本次寫入使用的資料庫 `context`
    static func insertRecord(for feeItem: FeeItemInfo, in context: ModelContext) {
        let record = FeeItemRecord(
            name: feeItem.name,
            calculation: feeItem.calculation.rawValue,
            rateBase: feeItem.rateBase.rawValue,
            rounding: feeItem.rounding.rawValue,
            defaultValue: feeItem.defaultValue,
            appliesToNewOrders: feeItem.appliesToNewOrders
        )
        context.insert(record)
    }
}
