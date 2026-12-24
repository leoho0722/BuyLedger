//
//  OrderService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

import ComposableArchitecture
import Foundation
import SwiftData

/// 訂單讀寫的操作入口；正式實作在 `liveValue`、Preview 在 `previewValue`、測試預設值在 `testValue`
struct OrderService: Sendable {

    // MARK: - Properties

    /// 讀取目前可顯示的訂單
    ///
    /// - Returns: 依日期排序且不含照片的訂單，照片另以 `fetchOrderPhotos` 讀取
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`；
    ///   資料解碼失敗時丟出 `.fetchFailed(underlying: RecordDecodingError)`
    var fetchOrders: FetchOrders

    /// 新增一筆訂單，編號已存在時不覆蓋
    ///
    /// - Parameter order: 要新增的訂單
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；查詢失敗時丟出
    ///   `.storage(.fetchFailed(underlying:))`；儲存失敗時丟出 `.storage(.saveFailed(underlying:))`
    var createOrder: CreateOrder

    /// 更新訂單但保留已存照片
    ///
    /// - Parameters:
    ///   - order: 要更新的訂單
    ///   - base: 編輯前讀到的訂單
    /// - Throws: 目前保存的內容和 `base` 不同時丟出 `.conflict(current:)`；查詢失敗時丟出
    ///   `.storage(.fetchFailed(underlying:))`；儲存失敗時丟出 `.storage(.saveFailed(underlying:))`
    var saveOrder: SaveOrder

    /// 依訂單編號讀取照片
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 保持儲存順序的照片；訂單不存在時為空陣列
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`
    var fetchOrderPhotos: FetchOrderPhotos

    /// 更新訂單並以傳入照片覆蓋已存照片
    ///
    /// - Parameters:
    ///   - order: 要更新的訂單與完整照片集合
    ///   - base: 編輯前讀到的訂單；只比對照片以外的內容
    /// - Throws: 目前保存的內容和 `base` 不同時丟出 `.conflict(current:)`；查詢失敗時丟出
    ///   `.storage(.fetchFailed(underlying:))`；儲存失敗時丟出 `.storage(.saveFailed(underlying:))`
    var saveOrderPersistingPhotos: SaveOrderPersistingPhotos

    /// 只更新訂單狀態，其他內容維持目前保存的值
    ///
    /// - Parameters:
    ///   - orders: 要更新的訂單與畫面上的狀態；已不存在的訂單略過
    ///   - status: 新的狀態；不可以是已合併
    /// - Returns: 更新後的訂單，依傳入的順序；不含照片，也不含已不存在的訂單
    /// - Throws: 有訂單在畫面不知情時被合併時丟出 `.statusConflict(current:)`，整批都不寫入；
    ///   查詢或儲存失敗時丟出 `.storage(_:)`
    var updateStatus: UpdateStatus

    /// 只更新一筆訂單的收款狀態，其他內容維持目前保存的值
    ///
    /// - Parameters:
    ///   - order: 要更新的訂單與畫面上的狀態
    ///   - status: 新的收款狀態
    /// - Returns: 更新後的訂單，不含照片；訂單已不存在時為空陣列
    /// - Throws: 訂單在畫面不知情時被合併時丟出 `.statusConflict(current:)`；
    ///   查詢或儲存失敗時丟出 `.storage(_:)`
    var updateReceiptStatus: UpdateReceiptStatus

    /// 刪除指定編號的訂單
    ///
    /// - Parameter id: 要刪除的訂單編號；不存在時不變更資料
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`；
    ///   儲存失敗時丟出 `.saveFailed(underlying:)`
    var removeOrder: RemoveOrder

    /// 建立合併訂單並標記來源訂單
    ///
    /// - Parameters:
    ///   - newOrder: 合併後要新增的訂單
    ///   - sources: 計算合併結果時讀到的來源訂單，寫入後標記為已合併
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；來源訂單已經改過或刪除時丟出
    ///   `.mergeSourcesChanged(current:)`；查詢失敗時丟出 `.storage(.fetchFailed(underlying:))`；
    ///   儲存失敗時丟出 `.storage(.saveFailed(underlying:))`
    var mergeOrders: MergeOrders
}

// MARK: - Nested Types

extension OrderService {

    /// `fetchOrders` 的函式型別
    typealias FetchOrders = @Sendable () async throws(PersistenceError) -> [LedgerOrder]

    /// `createOrder` 的函式型別
    typealias CreateOrder = @Sendable (_ order: LedgerOrder) async throws(OrderError) -> Void

    /// `saveOrder` 的函式型別
    typealias SaveOrder = @Sendable (
        _ order: LedgerOrder,
        _ base: LedgerOrder
    ) async throws(OrderError) -> Void

    /// `fetchOrderPhotos` 的函式型別
    typealias FetchOrderPhotos = @Sendable (
        _ id: LedgerOrder.ID
    ) async throws(PersistenceError) -> [Data]

    /// `saveOrderPersistingPhotos` 的函式型別
    typealias SaveOrderPersistingPhotos = @Sendable (
        _ order: LedgerOrder,
        _ base: LedgerOrder
    ) async throws(OrderError) -> Void

    /// `updateStatus` 的函式型別
    typealias UpdateStatus = @Sendable (
        _ orders: [SeenOrder],
        _ status: OrderStatus
    ) async throws(OrderError) -> [LedgerOrder]

    /// `updateReceiptStatus` 的函式型別
    typealias UpdateReceiptStatus = @Sendable (
        _ order: SeenOrder,
        _ status: PaymentReceiptStatus
    ) async throws(OrderError) -> [LedgerOrder]

    /// `removeOrder` 的函式型別
    typealias RemoveOrder = @Sendable (_ id: LedgerOrder.ID) async throws(PersistenceError) -> Void

    /// `mergeOrders` 的函式型別
    typealias MergeOrders = @Sendable (
        _ newOrder: LedgerOrder,
        _ sources: [LedgerOrder]
    ) async throws(OrderError) -> Void
}

// MARK: - DependencyKey

extension OrderService: DependencyKey {

    /// 正式 App 讀寫主要來源的資料庫；寫入共用資料庫時，由寫入器的掛勾在 SwiftData 重做
    ///
    /// 必須是 computed property，測試才能用 `withDependencies` 換掉 Database
    static var liveValue: Self {
        @Dependency(\.buyLedgerDatabase) var database
        @Dependency(\.sharedEnvironment) var environment
        @Dependency(\.ledgerMirroring) var mirroring
        @Dependency(\.uuid) var uuid
        guard let environment, let mirroring else {
            // 只讀寫 SwiftData 時，寫入會在下次對齊時被共用資料庫的內容取代
            fatalError(
                "sharedEnvironment and ledgerMirroring must be injected "
                    + "before OrderService.liveValue is used."
            )
        }
        return OrderMirror(
            database: database,
            environment: environment,
            mirroring: mirroring,
            makeUUID: { [uuid] in uuid() }
        ).service
    }

    #if DEBUG

    /// Preview 使用各 Service 共用、只存在記憶體的資料庫執行訂單操作
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "OrderService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        @Dependency(\.buyLedgerDatabase) var database
        return .swiftData(database: database)
    }

    #endif

    /// 測試預設值；每個 closure 都必須由測試明確覆寫
    static var testValue: Self {
        Self(
            fetchOrders: unimplemented("OrderService.fetchOrders", placeholder: []),
            createOrder: unimplemented("OrderService.createOrder"),
            saveOrder: unimplemented("OrderService.saveOrder"),
            fetchOrderPhotos: unimplemented("OrderService.fetchOrderPhotos", placeholder: []),
            saveOrderPersistingPhotos: unimplemented("OrderService.saveOrderPersistingPhotos"),
            updateStatus: unimplemented("OrderService.updateStatus", placeholder: []),
            updateReceiptStatus: unimplemented(
                "OrderService.updateReceiptStatus",
                placeholder: []
            ),
            removeOrder: unimplemented("OrderService.removeOrder"),
            mergeOrders: unimplemented("OrderService.mergeOrders")
        )
    }
}

// MARK: - Internal Method

extension OrderService {

    /// 只讀寫 SwiftData 的訂單操作
    ///
    /// 更新時不比對編輯前的內容；訂單不存在時，存檔會新增它
    ///
    /// - Parameter database: 要讀寫的資料庫
    /// - Returns: 不會在共用資料庫重做寫入的訂單 Service
    static func swiftData(database: any BuyLedgerDatabaseProtocol) -> Self {
        Self(
            fetchOrders: { () throws(PersistenceError) in
                try await database.read { context throws(PersistenceError) in
                    try Self.fetchOrders(in: context)
                }
            },
            createOrder: { order throws(OrderError) in
                try await database.write { context throws(OrderError) in
                    let existing: OrderRecord?
                    do throws(PersistenceError) {
                        existing = try Self.fetchRecord(id: order.id, in: context)
                    } catch {
                        throw .storage(error)
                    }
                    guard existing == nil else {
                        throw .identifierCollision(id: order.id)
                    }
                    context.insert(OrderRecord(order: order))
                }
            },
            saveOrder: { order, _ throws(OrderError) in
                try await OrderError.mapStorage { () async throws(PersistenceError) in
                    try await database.write { context throws(PersistenceError) in
                        try Self.upsert(order, persistingPhotos: false, in: context)
                    }
                }
            },
            fetchOrderPhotos: { id throws(PersistenceError) in
                try await database.read { context throws(PersistenceError) in
                    var descriptor = Self.orderDescriptor(id: id)
                    descriptor.propertiesToFetch = [\.photos]
                    return try PersistenceError.mapFetch {
                        try context.fetch(descriptor).first?.photos ?? []
                    }
                }
            },
            saveOrderPersistingPhotos: { order, _ throws(OrderError) in
                try await OrderError.mapStorage { () async throws(PersistenceError) in
                    try await database.write { context throws(PersistenceError) in
                        try Self.upsert(order, persistingPhotos: true, in: context)
                    }
                }
            },
            updateStatus: { orders, status throws(OrderError) in
                try await OrderError.mapStorage { () async throws(PersistenceError) in
                    try await database.write { context throws(PersistenceError) in
                        try Self.updateRecords(ids: orders.map(\.id), in: context) {
                            $0.status = status
                        }
                    }
                }
            },
            updateReceiptStatus: { order, status throws(OrderError) in
                try await OrderError.mapStorage { () async throws(PersistenceError) in
                    try await database.write { context throws(PersistenceError) in
                        try Self.updateRecords(ids: [order.id], in: context) {
                            $0.paymentReceiptStatus = status.rawValue
                        }
                    }
                }
            },
            removeOrder: { id throws(PersistenceError) in
                try await database.write { context throws(PersistenceError) in
                    let descriptor = Self.orderDescriptor(id: id)
                    let records = try PersistenceError.mapFetch {
                        try context.fetch(descriptor)
                    }
                    for record in records {
                        context.delete(record)
                    }
                }
            },
            mergeOrders: { newOrder, sources throws(OrderError) in
                try await mergeCommittedOrders(
                    newOrder,
                    consumedIDs: sources.map(\.id),
                    database: database
                )
            }
        )
    }

    /// 在 SwiftData 重做共用資料庫已提交的整筆存檔；更新既有記錄時保留照片
    ///
    /// - Parameters:
    ///   - orders: 共用資料庫提交後的訂單；空陣列不變更資料
    ///   - database: 要寫入的資料庫
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`；
    ///   儲存失敗時丟出 `.saveFailed(underlying:)`
    static func saveCommittedOrders(
        _ orders: [LedgerOrder],
        database: any BuyLedgerDatabaseProtocol
    ) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            try saveOrders(orders, in: context)
        }
    }

    /// 在 SwiftData 新增合併後的訂單，並把來源訂單標記為已合併
    ///
    /// - Parameters:
    ///   - newOrder: 合併後的訂單
    ///   - consumedIDs: 來源訂單的編號
    ///   - database: 要寫入的資料庫
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；查詢失敗時丟出
    ///   `.storage(.fetchFailed(underlying:))`；儲存失敗時丟出 `.storage(.saveFailed(underlying:))`
    static func mergeCommittedOrders(
        _ newOrder: LedgerOrder,
        consumedIDs: [LedgerOrder.ID],
        database: any BuyLedgerDatabaseProtocol
    ) async throws(OrderError) {
        try await database.write { context throws(OrderError) in
            try mergeOrders(newOrder, consumedIDs: consumedIDs, in: context)
        }
    }
}

// MARK: - Private Method

private extension OrderService {

    /// 讀出全部訂單並依日期由新到舊排序，日期相同時依編號
    ///
    /// - Parameter context: 本次讀取使用的資料庫 `context`
    /// - Returns: 不含照片內容的訂單，照片另以 `fetchOrderPhotos` 讀取
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`；
    ///   資料解碼失敗時丟出 `.fetchFailed(underlying: RecordDecodingError)`
    static func fetchOrders(in context: ModelContext) throws(PersistenceError) -> [LedgerOrder] {
        var descriptor = FetchDescriptor<OrderRecord>(sortBy: [
            SortDescriptor(\.date, order: .reverse),
            // 預設的字串比較隨語系改變且數字依數值比較，指定位元組順序才與 `LedgerReadOrder` 相同
            SortDescriptor(\.id, comparator: .lexical),
        ])
        descriptor.propertiesToFetch = OrderRecord.propertiesToFetchExcludingPhotos
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        var orders: [LedgerOrder] = []
        orders.reserveCapacity(records.count)
        for record in records {
            orders.append(try record.toDomain(includingPhotos: false))
        }
        return orders
    }

    /// 讀出指定編號的第一筆訂單記錄
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Returns: 編號相符的第一筆記錄；不存在時為 `nil`
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func fetchRecord(
        id: LedgerOrder.ID,
        in context: ModelContext
    ) throws(PersistenceError) -> OrderRecord? {
        let descriptor = orderDescriptor(id: id)
        return try PersistenceError.mapFetch {
            try context.fetch(descriptor).first
        }
    }

    /// 建立依訂單編號篩選的記錄描述
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 依編號篩選的訂單描述
    static func orderDescriptor(id: LedgerOrder.ID) -> FetchDescriptor<OrderRecord> {
        FetchDescriptor<OrderRecord>(predicate: #Predicate { $0.id == id })
    }

    /// 以單筆讀取結果新增或更新訂單；依旗標決定是否也覆蓋照片
    ///
    /// - Parameters:
    ///   - order: 要新增或更新的訂單
    ///   - persistingPhotos: 是否以輸入訂單的照片覆蓋既有照片
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`
    static func upsert(
        _ order: LedgerOrder,
        persistingPhotos: Bool,
        in context: ModelContext
    ) throws(PersistenceError) {
        let existing = try fetchRecord(id: order.id, in: context)
        if let existing {
            existing.apply(order)
            if persistingPhotos {
                existing.photos = order.photos
            }
        } else {
            context.insert(OrderRecord(order: order))
        }
    }

    /// 在同一次寫入內批次新增或更新訂單；更新既有記錄時保留照片
    ///
    /// - Parameters:
    ///   - orders: 要新增或更新的訂單；空陣列不變更資料
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func saveOrders(
        _ orders: [LedgerOrder],
        in context: ModelContext
    ) throws(PersistenceError) {
        guard !orders.isEmpty else {
            return
        }
        let recordByID = try fetchRecords(ids: Set(orders.map(\.id)), in: context)
        for order in orders {
            if let record = recordByID[order.id] {
                record.apply(order)
            } else {
                context.insert(OrderRecord(order: order))
            }
        }
    }

    /// 改寫指定編號的記錄；已不存在的編號略過
    ///
    /// - Parameters:
    ///   - ids: 要改寫的訂單編號
    ///   - context: 本次寫入使用的資料庫 `context`
    ///   - update: 改寫一筆記錄的方式
    /// - Returns: 改寫後的訂單，依 `ids` 的順序且不含照片
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`；
    ///   資料解碼失敗時丟出 `.fetchFailed(underlying: RecordDecodingError)`
    static func updateRecords(
        ids: [LedgerOrder.ID],
        in context: ModelContext,
        _ update: (OrderRecord) -> Void
    ) throws(PersistenceError) -> [LedgerOrder] {
        let recordByID = try fetchRecords(ids: Set(ids), in: context)
        var updatedOrders: [LedgerOrder] = []
        for id in ids {
            guard let record = recordByID[id] else {
                continue
            }
            update(record)
            updatedOrders.append(try record.toDomain(includingPhotos: false))
        }
        return updatedOrders
    }

    /// 讀出指定編號的訂單記錄
    ///
    /// - Parameters:
    ///   - ids: 訂單編號
    ///   - context: 本次讀取使用的資料庫 `context`
    /// - Returns: 以編號對應的記錄
    /// - Throws: 查詢失敗時丟出 `.fetchFailed(underlying:)`
    static func fetchRecords(
        ids: Set<LedgerOrder.ID>,
        in context: ModelContext
    ) throws(PersistenceError) -> [LedgerOrder.ID: OrderRecord] {
        let descriptor = FetchDescriptor<OrderRecord>(predicate: idMembershipPredicate(ids))
        let records = try PersistenceError.mapFetch {
            try context.fetch(descriptor)
        }
        return Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    }

    /// 建立依訂單編號集合查詢的條件
    ///
    /// - Parameter ids: 目標訂單編號集合
    /// - Returns: 僅命中指定編號的查詢條件
    static func idMembershipPredicate(_ ids: Set<String>) -> Predicate<OrderRecord> {
        #Predicate<OrderRecord> { ids.contains($0.id) }
    }

    /// 建立合併訂單並將指定來源訂單標記為已合併
    ///
    /// - Parameters:
    ///   - newOrder: 合併後的訂單
    ///   - consumedIDs: 被合併消耗的訂單編號
    ///   - context: 本次寫入使用的資料庫 `context`
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；
    ///   查詢或儲存失敗時將持久層錯誤包入 `.storage(_:)`
    static func mergeOrders(
        _ newOrder: LedgerOrder,
        consumedIDs: [LedgerOrder.ID],
        in context: ModelContext
    ) throws(OrderError) {
        let existing: OrderRecord?
        do {
            existing = try fetchRecord(id: newOrder.id, in: context)
        } catch {
            throw .storage(error)
        }
        guard existing == nil else {
            throw .identifierCollision(id: newOrder.id)
        }

        context.insert(OrderRecord(order: newOrder))
        let consumedDescriptor = FetchDescriptor<OrderRecord>(
            predicate: idMembershipPredicate(Set(consumedIDs))
        )
        let records: [OrderRecord]
        do {
            records = try PersistenceError.mapFetch {
                try context.fetch(consumedDescriptor)
            }
        } catch {
            throw .storage(error)
        }
        for record in records where record.id != newOrder.id {
            record.status = .merged
        }
    }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供 reducer 以 `@Dependency(\.orderService)` 取得的 Order Service
    var orderService: OrderService {
        get { self[OrderService.self] }
        set { self[OrderService.self] = newValue }
    }
}
