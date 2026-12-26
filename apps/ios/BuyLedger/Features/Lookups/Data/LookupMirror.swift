//
//  LookupMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 讓主檔的寫入先後在 SwiftData 與共用資料庫執行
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
    ///   - mirroring: 決定先後順序並在第二個資料庫重做的方式
    init(database: any BuyLedgerDatabaseProtocol, mirroring: LedgerMirroring) {
        pair = MirroredPair(
            legacy: .swiftData(database: database),
            shared: SharedLookupAdapter(environment: mirroring.environment).service,
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension LookupMirror {

    /// 讀取只用主要來源，寫入在兩邊各做一次的主檔 Service
    var service: LookupService {
        LookupService(
            fetchCatalog: {
                await pair.read { service in
                    await service.fetchCatalog()
                }
            },
            addItem: { kind, addition throws(PersistenceError) in
                try await writeReturningCatalog("addItem") { service throws(PersistenceError) in
                    try await service.addItem(kind, addition)
                }
            },
            removeItem: { kind, name throws(PersistenceError) in
                try await writeReturningCatalog("removeItem") { service throws(PersistenceError) in
                    try await service.removeItem(kind, name)
                }
            },
            renameItem: { kind, rename throws(PersistenceError) in
                try await pair.write(
                    "renameItem",
                    describing: { $0.map { describe(catalog: $0) } ?? unchanged }
                ) { service throws(PersistenceError) in
                    try await service.renameItem(kind, rename)
                }
            },
            countOrders: { paymentMethod throws(PersistenceError) in
                try await pair.read { service throws(PersistenceError) in
                    try await service.countOrders(paymentMethod)
                }
            },
            applyPaymentMethodEdit: { originalName, newName, flags throws(PersistenceError) in
                try await pair.write(
                    "applyPaymentMethodEdit",
                    describing: { result in
                        result.map {
                            describe(catalog: $0.catalog, affectedOrders: $0.affectedOrders)
                        } ?? unchanged
                    }
                ) { service throws(PersistenceError) in
                    try await service.applyPaymentMethodEdit(originalName, newName, flags)
                }
            },
            addFeeItem: { feeItem throws(PersistenceError) in
                try await pair.write("addFeeItem", describing: describe(feeItemOutcome:)) {
                    service throws(PersistenceError) in
                    try await service.addFeeItem(feeItem)
                }
            },
            removeFeeItem: { name throws(PersistenceError) in
                try await writeReturningCatalog("removeFeeItem") {
                    service throws(PersistenceError) in
                    try await service.removeFeeItem(name)
                }
            },
            updateFeeItem: { originalName, edited, onCollision throws(PersistenceError) in
                try await pair.write("updateFeeItem", describing: describe(feeItemOutcome:)) {
                    service throws(PersistenceError) in
                    try await service.updateFeeItem(originalName, edited, onCollision)
                }
            },
            updateOrderSource: { originalName, edited, onCollision throws(PersistenceError) in
                try await pair.write(
                    "updateOrderSource",
                    describing: describe(orderSourceOutcome:)
                ) { service throws(PersistenceError) in
                    try await service.updateOrderSource(originalName, edited, onCollision)
                }
            },
            addAcceptedPaymentMethod: { orderSourceName, addition throws(PersistenceError) in
                try await writeReturningCatalog("addAcceptedPaymentMethod") {
                    service throws(PersistenceError) in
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

private extension LookupMirror {

    /// 沒有寫入的結果
    var unchanged: ReturnedContent {
        ReturnedContent(resultCode: "unchanged")
    }
}

// MARK: - Private Method

private extension LookupMirror {

    /// 執行一次只交回完整目錄的寫入
    ///
    /// - Parameters:
    ///   - operationName: 寫進問題紀錄的操作名稱
    ///   - operation: 以收到的 Service 執行寫入
    /// - Returns: 主要來源寫入後的完整目錄
    /// - Throws: 主要來源的錯誤
    func writeReturningCatalog(
        _ operationName: String,
        _ operation: @escaping @Sendable (
            LookupService
        ) async throws(PersistenceError) -> LookupCatalog
    ) async throws(PersistenceError) -> LookupCatalog {
        try await pair.write(operationName, describing: { describe(catalog: $0) }, operation)
    }

    /// 攤平完整目錄與改寫的訂單
    ///
    /// - Parameters:
    ///   - catalog: 完整目錄，順序不同也算不同
    ///   - affectedOrders: 跟著改寫的訂單；SwiftData 沒有指定它的順序，依編號排序後再比
    /// - Returns: 可以比較的內容
    func describe(catalog: LookupCatalog, affectedOrders: [LedgerOrder] = []) -> ReturnedContent {
        let content = ReturnedContent(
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
        let sortedOrders = affectedOrders.sorted { $0.id.precedesInUTF8($1.id) }
        return content.appending(ReturnedContent(orders: sortedOrders), prefix: "affectedOrders.")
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

    /// 攤平費用項目寫入的結果
    ///
    /// - Parameter feeItemOutcome: 寫入的結果，或被拒絕的原因
    /// - Returns: 可以比較的內容
    func describe(feeItemOutcome: FeeItemWriteOutcome) -> ReturnedContent {
        switch feeItemOutcome {
        case .written(let result):
            return describe(catalog: result.catalog, affectedOrders: result.affectedOrders)

        case .rejected(let rejection):
            return describe(rejection: SharedLookupRejection(rejection))
        }
    }

    /// 攤平訂單來源寫入的結果
    ///
    /// - Parameter orderSourceOutcome: 寫入的結果，或被拒絕的原因
    /// - Returns: 可以比較的內容
    func describe(orderSourceOutcome: OrderSourceWriteOutcome) -> ReturnedContent {
        switch orderSourceOutcome {
        case .written(let catalog):
            return describe(catalog: catalog)

        case .rejected(let rejection):
            return describe(rejection: SharedLookupRejection(rejection))
        }
    }

    /// 攤平被拒絕的原因；代碼會寫進問題紀錄，使用者取的名稱只用來比較
    ///
    /// - Parameter rejection: 被拒絕的原因
    /// - Returns: 可以比較的內容
    func describe(rejection: SharedLookupRejection) -> ReturnedContent {
        ReturnedContent(
            resultCode: "rejected.\(rejection.reason)",
            fields: ["rejection": .strings(rejection.names)]
        )
    }
}
