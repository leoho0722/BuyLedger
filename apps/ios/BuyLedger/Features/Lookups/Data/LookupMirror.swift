//
//  LookupMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared

/// 比較兩個資料庫讀取主檔的結果，只用在資料遷移的比對
struct LookupMirror: Sendable {

    // MARK: - Properties

    /// 兩個資料庫的主檔讀取
    let pair: MirroredPair<Reads>
}

// MARK: - Nested Types

extension LookupMirror {

    /// 一個資料庫要比較的讀取
    struct Reads: Sendable {

        /// 讀取完整目錄
        let fetchCatalog: LookupService.FetchCatalog

        /// 計算使用指定付款方式的訂單數
        let countOrders: LookupService.CountOrders
    }
}

// MARK: - Init

extension LookupMirror {

    /// 以兩個資料庫建立；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - database: SwiftData 的資料庫
    ///   - environment: 共用模組的物件
    ///   - mirroring: 決定先讀哪一個資料庫
    init(
        database: any BuyLedgerDatabaseProtocol,
        environment: KotlinReference<SharedEnvironment>,
        mirroring: LedgerMirroring
    ) {
        let legacy = LookupService.swiftData(database: database)
        let shared = SharedLookupReader(environment: environment)
        pair = MirroredPair(
            legacy: Reads(
                fetchCatalog: legacy.fetchCatalog,
                countOrders: legacy.countOrders
            ),
            shared: Reads(
                fetchCatalog: shared.fetchCatalog,
                countOrders: shared.countOrders
            ),
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension LookupMirror {

    /// 比較兩個資料庫讀取結果的探針
    var readProbes: [LedgerReadProbe] {
        [
            pair.readProbe("fetchCatalog", describing: describe(readResult:)) {
                reads throws(PersistenceError) in
                await reads.fetchCatalog()
            },
            pair.readProbe("countOrders", describing: describe(orderCounts:)) {
                reads throws(PersistenceError) in
                var counts: [Int] = []
                for method in await reads.fetchCatalog().catalog.paymentMethods {
                    counts.append(try await reads.countOrders(method.name))
                }
                return counts
            },
        ]
    }
}

// MARK: - Private Method

private extension LookupMirror {

    /// 攤平完整目錄
    ///
    /// - Parameter catalog: 完整目錄，順序不同也算不同
    /// - Returns: 可以比較的內容
    func describe(catalog: LookupCatalog) -> ReturnedContent {
        ReturnedContent(
            fields: [
                "categories": .strings(catalog.categories),
                "paymentMethods": .list(
                    catalog.paymentMethods.map {
                        .fields(DatasetLine(LegacyPaymentMethod($0)).fields)
                    }
                ),
                "orderSources": .list(
                    catalog.orderSourceInfos.map {
                        .fields(DatasetLine(LegacyOrderSource($0)).fields)
                    }
                ),
                "reconciliationStatuses": .strings(catalog.reconciliationStatuses),
                "feeItems": .list(
                    catalog.feeItems.map {
                        .fields(DatasetLine(LegacyFeeItem($0)).fields)
                    }
                ),
            ]
        )
    }

    /// 攤平讀取目錄的結果，讀取失敗的種類也要相同
    ///
    /// - Parameter readResult: 目錄與讀取失敗的種類
    /// - Returns: 可以比較的內容
    func describe(readResult: LookupCatalogReadResult) -> ReturnedContent {
        let failures = LookupCatalogKind.allCases.map { readResult.failedKinds.contains($0) }
        return describe(catalog: readResult.catalog)
            .appending(ReturnedContent(fields: ["failedKinds": .list(failures.map { .bool($0) })]))
    }

    /// 攤平各付款方式的訂單數
    ///
    /// - Parameter orderCounts: 依目錄順序的訂單數
    /// - Returns: 可以比較的內容
    func describe(orderCounts: [Int]) -> ReturnedContent {
        ReturnedContent(fields: ["count": .list(orderCounts.map { .integer(Int64($0)) })])
    }
}
