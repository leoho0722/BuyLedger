//
//  LegacyLookupReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import OSLog
import SwiftData

/// 讀取 SwiftData 的主檔，只用在切換之前和共用資料庫比對
struct LegacyLookupReader: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - Internal Method

extension LegacyLookupReader {

    /// 單次讀出完整目錄，每一種主檔依名稱排序
    ///
    /// - Returns: 目錄與讀取失敗的種類，失敗的種類在目錄內是空清單
    func fetchCatalog() async -> LookupCatalogReadResult {
        await database.read { context in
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
                AppLogger.persistence.warning("SwiftData 有讀不出來的主檔")
            }
            return LookupCatalogReadResult(catalog: catalog, failedKinds: failedKinds)
        }
    }

    /// 計算使用指定付款方式的訂單數
    ///
    /// - Parameter paymentMethod: 付款方式名稱
    /// - Returns: 訂單數
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func countOrders(paymentMethod: String) async throws(PersistenceError) -> Int {
        try await database.read { context throws(PersistenceError) in
            let descriptor = FetchDescriptor<OrderRecord>(
                predicate: #Predicate { $0.paymentMethod == paymentMethod }
            )
            return try PersistenceError.mapFetch {
                try context.fetchCount(descriptor)
            }
        }
    }
}

// MARK: - Private Method

private extension LegacyLookupReader {

    /// 依主檔種類讀出項目，放進目錄對應的欄位
    ///
    /// - Parameters:
    ///   - kind: 要讀取的主檔種類
    ///   - catalog: 接收讀出結果的目錄，只更新該種類的欄位
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func readItems(
        _ kind: LookupCatalogKind,
        into catalog: inout LookupCatalog,
        in context: ModelContext
    ) throws(PersistenceError) {
        switch kind {
        case .orderSource:
            let records = try fetchSorted(OrderSourceRecord.self, by: \.name, in: context)
            catalog.orderSourceInfos = records.map(makeOrderSource(from:))

        case .category:
            catalog.categories = try fetchSorted(CategoryRecord.self, by: \.name, in: context)
                .map(\.name)

        case .paymentMethod:
            catalog.paymentMethods = try fetchSorted(
                PaymentMethodRecord.self,
                by: \.name,
                in: context
            )
            .map { PaymentMethodInfo(name: $0.name, flags: $0.flags) }

        case .reconciliationStatus:
            catalog.reconciliationStatuses = try fetchSorted(
                ReconciliationStatusRecord.self,
                by: \.name,
                in: context
            )
            .map(\.name)

        case .feeItem:
            catalog.feeItems = try fetchSorted(FeeItemRecord.self, by: \.name, in: context)
                .map { record throws(PersistenceError) in
                    try makeFeeItem(from: record)
                }
        }
    }

    /// 讀出一種主檔的全部記錄，依使用者語言的名稱順序排列
    ///
    /// - Parameters:
    ///   - recordType: 要讀取的記錄型別
    ///   - name: 記錄的名稱
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Returns: 排好的記錄
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying:)`
    func fetchSorted<Record: PersistentModel>(
        _ recordType: Record.Type,
        by name: KeyPath<Record, String>,
        in context: ModelContext
    ) throws(PersistenceError) -> [Record] {
        let records = try PersistenceError.mapFetch {
            try context.fetch(FetchDescriptor<Record>())
        }
        return records.sorted { lhs, rhs in
            LookupNameOrdering.areInIncreasingOrder(lhs[keyPath: name], rhs[keyPath: name])
        }
    }

    /// 把訂單來源記錄轉成 domain 值
    ///
    /// - Parameter record: 訂單來源記錄
    /// - Returns: 對應的訂單來源與其設定
    func makeOrderSource(from record: OrderSourceRecord) -> OrderSourceInfo {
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

    /// 把費用項目記錄轉成 domain 值；原始字串轉不回列舉時丟出錯誤，不靜默略過
    ///
    /// - Parameter record: 費用項目記錄
    /// - Returns: 對應的費用項目
    /// - Throws: 列舉的原始字串無法解析時，丟出帶 `RecordDecodingError` 的 `.fetchFailed(underlying:)`
    func makeFeeItem(from record: FeeItemRecord) throws(PersistenceError) -> FeeItemInfo {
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
    func decodingError(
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
}
