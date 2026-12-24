//
//  LookupMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared

/// 依主要來源讀寫主檔，並可以比較兩個資料庫的讀取結果
struct LookupMirror: Sendable {

    // MARK: - Properties

    /// 兩個資料庫的主檔 Service
    let pair: MirroredPair<LookupService>
}

// MARK: - Init

extension LookupMirror {

    /// 以兩個資料庫建立；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - database: SwiftData 的資料庫
    ///   - environment: 共用模組的物件
    ///   - mirroring: 決定主要來源與要求比對的方式
    init(
        database: any BuyLedgerDatabaseProtocol,
        environment: KotlinReference<SharedEnvironment>,
        mirroring: LedgerMirroring
    ) {
        let adapter = SharedLookupAdapter(
            environment: environment,
            onUnreadableResult: mirroring.confirmUnreadableWrite
        )
        pair = MirroredPair(
            legacy: .swiftData(database: database),
            shared: adapter.service,
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension LookupMirror {

    /// 讀寫都用主要來源的主檔 Service
    var service: LookupService {
        LookupService(
            fetchCatalog: {
                await pair.read { service in
                    await service.fetchCatalog()
                }
            },
            addItem: { kind, addition throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.addItem(kind, addition)
                }
            },
            removeItem: { kind, name throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.removeItem(kind, name)
                }
            },
            renameItem: { kind, rename throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.renameItem(kind, rename)
                }
            },
            countOrders: { paymentMethod throws(PersistenceError) in
                try await pair.read { service throws(PersistenceError) in
                    try await service.countOrders(paymentMethod)
                }
            },
            applyPaymentMethodEdit: { originalName, newName, flags throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.applyPaymentMethodEdit(originalName, newName, flags)
                }
            },
            addFeeItem: { feeItem throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.addFeeItem(feeItem)
                }
            },
            removeFeeItem: { name throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.removeFeeItem(name)
                }
            },
            updateFeeItem: { originalName, edited, onCollision throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.updateFeeItem(originalName, edited, onCollision)
                }
            },
            updateOrderSource: { originalName, edited, onCollision throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.updateOrderSource(originalName, edited, onCollision)
                }
            },
            addAcceptedPaymentMethod: { orderSourceName, addition throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.addAcceptedPaymentMethod(orderSourceName, addition)
                }
            }
        )
    }

    /// 比較兩個資料庫讀取結果的探針
    var readProbes: [LedgerReadProbe] {
        [
            pair.readProbe("fetchCatalog", describing: describe(readResult:)) {
                service throws(PersistenceError) in
                await service.fetchCatalog()
            },
            pair.readProbe("countOrders", describing: describe(orderCounts:)) {
                service throws(PersistenceError) in
                var counts: [Int] = []
                for method in await service.fetchCatalog().catalog.paymentMethods {
                    counts.append(try await service.countOrders(method.name))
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
