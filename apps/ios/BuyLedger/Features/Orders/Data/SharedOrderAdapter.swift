//
//  SharedOrderAdapter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation

/// 以共用資料庫執行 `OrderService` 的操作
struct SharedOrderAdapter: Sendable {

    // MARK: - Properties

    /// 讀取照片檔的方式
    var photoReader = SharedPhotoReader()

    /// 共用模組的訂單讀寫
    private let ledger: KotlinReference<SharedData.OrderLedger>

    /// 放照片暫存檔的地方
    private let photoStaging: SharedPhotoStaging

    /// 執行寫入的方式
    private let writeRunner: SharedWriteRunner

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameters:
    ///   - environment: 共用模組的物件
    ///   - makeUUID: 產生照片暫存檔的檔名
    ///   - onUnreadableResult: 已經寫入，卻讀不懂結果時執行
    init(
        environment: KotlinReference<SharedEnvironment>,
        makeUUID: @escaping @Sendable () -> UUID,
        onUnreadableResult: @escaping @Sendable () async -> Void
    ) {
        ledger = KotlinReference(environment.object.orderLedger())
        photoStaging = SharedPhotoStaging(
            directory: URL(filePath: ledger.object.photoStagingDirectory),
            makeUUID: makeUUID
        )
        writeRunner = SharedWriteRunner(onUnreadableResult: onUnreadableResult)
    }
}

// MARK: - Computed Properties

extension SharedOrderAdapter {

    /// 讀寫共用資料庫的訂單 Service
    var service: OrderService {
        OrderService(
            fetchOrders: fetchOrders,
            createOrder: { order throws(OrderError) in
                try await writeRunner.run { () async throws(OrderError) in
                    try await createOrder(order)
                }
            },
            saveOrder: { order throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await saveOrders([order])
                }
            },
            saveOrders: { orders throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await saveOrders(orders)
                }
            },
            fetchOrderPhotos: fetchOrderPhotos,
            saveOrderPersistingPhotos: { order throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await saveOrderPersistingPhotos(order)
                }
            },
            removeOrder: { id throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await removeOrder(id: id)
                }
            },
            mergeOrders: { newOrder, consumedIDs throws(OrderError) in
                try await writeRunner.run { () async throws(OrderError) in
                    try await mergeOrders(into: newOrder, consumedIDs: consumedIDs)
                }
            }
        )
    }
}

// MARK: - Private Method

private extension SharedOrderAdapter {

    /// 讀取全部訂單，順序和 SwiftData 相同
    ///
    /// - Returns: 不含照片的訂單
    /// - Throws: 讀取失敗或有讀不懂的值時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func fetchOrders() async throws(PersistenceError) -> [LedgerOrder] {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await ledger.object.fetchOrders()
            }
            switch result.sealedType() {
            case .loaded(let result):
                return try result.value.orders.map { order throws(SharedLedgerError) in
                    try SharedRecordDecoder().decode(order)
                }

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 讀取一筆訂單的照片
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 保持儲存順序的照片；訂單不存在時為空陣列
    /// - Throws: 有任何一張照片讀不出來時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func fetchOrderPhotos(id: LedgerOrder.ID) async throws(PersistenceError) -> [Data] {
        do throws(SharedLedgerError) {
            if let photos = try await readPhotos(ofOrder: id) {
                return photos
            }
            // 取得檔案位置之後照片可能剛好被換掉，舊檔案已經刪除，重新取得位置再讀一次
            if let photos = try await readPhotos(ofOrder: id) {
                return photos
            }
            throw .photoFileUnreadable
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 取得一筆訂單的照片檔位置並讀出內容
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 保持儲存順序的照片；取得位置之後有任何一個檔案讀不出來，或內容和紀錄不同時為 `nil`
    /// - Throws: 照片檔不在或大小和紀錄不同時丟出 `.photoFileUnreadable`，
    ///   其他取不到位置的原因丟出對應的 `SharedLedgerError`
    func readPhotos(ofOrder id: LedgerOrder.ID) async throws(SharedLedgerError) -> [Data]? {
        let result = try await SharedLedgerError.mapCall {
            try await ledger.object.fetchOrderPhotos(orderId: id)
        }
        switch result.sealedType() {
        case .loaded(let result):
            return photoReader.readPhotos(result.value.photos)

        case .failed(let result):
            guard result.value.failure.kind != .PHOTO_CORRUPTION else {
                throw .photoFileUnreadable
            }
            throw SharedLedgerError(result.value.failure)
        }
    }

    /// 新增一筆訂單，編號已存在時不覆蓋
    ///
    /// - Parameter order: 要新增的訂單
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func createOrder(_ order: LedgerOrder) async throws(OrderError) {
        try await insert(order) { order in
            try await ledger.object.createOrder(order: order.object)
        }
    }

    /// 建立合併訂單並標記來源訂單
    ///
    /// - Parameters:
    ///   - newOrder: 合併後要新增的訂單
    ///   - consumedIDs: 要標記為已合併的來源訂單編號
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func mergeOrders(
        into newOrder: LedgerOrder,
        consumedIDs: [LedgerOrder.ID]
    ) async throws(OrderError) {
        try await insert(newOrder) { order in
            try await ledger.object.mergeOrders(
                newOrder: order.object,
                consumedIds: consumedIDs
            )
        }
    }

    /// 新增或更新多筆訂單，保留已存照片
    ///
    /// - Parameter orders: 要新增或更新的訂單；空陣列不變更資料
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func saveOrders(_ orders: [LedgerOrder]) async throws(PersistenceError) {
        do throws(SharedLedgerError) {
            try await photoStaging.withFiles(for: orders.map(\.photos)) {
                photoPaths throws(SharedLedgerError) in
                let stagedOrders = try zip(orders, photoPaths).map {
                    order, photoPaths throws(SharedLedgerError) in
                    try stagedOrder(order, photoPaths: photoPaths)
                }
                try await SharedLedgerError.mapWrite {
                    try await ledger.object.saveOrders(orders: stagedOrders.map(\.object))
                }
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 新增或更新訂單並以傳入照片覆蓋已存照片
    ///
    /// - Parameter order: 要新增或更新的訂單與完整照片集合
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func saveOrderPersistingPhotos(_ order: LedgerOrder) async throws(PersistenceError) {
        do throws(SharedLedgerError) {
            try await withStagedOrder(order) { order throws(SharedLedgerError) in
                try await SharedLedgerError.mapWrite {
                    try await ledger.object.saveOrderPersistingPhotos(order: order.object)
                }
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 刪除一筆訂單
    ///
    /// - Parameter id: 要刪除的訂單編號；不存在時不變更資料
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func removeOrder(id: LedgerOrder.ID) async throws(PersistenceError) {
        do throws(SharedLedgerError) {
            try await SharedLedgerError.mapWrite {
                try await ledger.object.removeOrder(orderId: id)
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 執行一次新增訂單的操作
    ///
    /// - Parameters:
    ///   - order: 要新增的訂單
    ///   - operation: 呼叫共用模組的操作
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func insert(
        _ order: LedgerOrder,
        _ operation: (
            KotlinReference<SharedData.StagedOrder>
        ) async throws(any Error) -> any SharedData.OrderCreationResult
    ) async throws(OrderError) {
        let result: any SharedData.OrderCreationResult
        do throws(SharedLedgerError) {
            result = try await withStagedOrder(order) { order throws(SharedLedgerError) in
                try await SharedLedgerError.mapCall {
                    try await operation(order)
                }
            }
        } catch {
            throw .storage(.saveFailed(underlying: error))
        }

        switch result.sealedType() {
        case .created:
            return

        case .identifierCollision(let result):
            throw .identifierCollision(id: result.value.orderId)

        case .failed(let result):
            throw .storage(.saveFailed(underlying: SharedLedgerError(result.value.failure)))
        }
    }

    /// 把照片寫成暫存檔，連同訂單交給一次操作
    ///
    /// - Parameters:
    ///   - order: 要寫入的訂單
    ///   - operation: 使用訂單與暫存檔的操作
    /// - Returns: 操作的結果
    /// - Throws: 訂單存不進共用資料庫或寫不出暫存檔時丟出 `.failed(diagnosticCode:)`，
    ///   否則丟出操作本身的錯誤
    func withStagedOrder<Value>(
        _ order: LedgerOrder,
        _ operation: (
            KotlinReference<SharedData.StagedOrder>
        ) async throws(SharedLedgerError) -> Value
    ) async throws(SharedLedgerError) -> Value {
        try await photoStaging.withFiles(for: [order.photos]) {
            photoPaths throws(SharedLedgerError) in
            try await operation(try stagedOrder(order, photoPaths: photoPaths.flatMap(\.self)))
        }
    }

    /// 組成交給共用模組的訂單，經過的轉換和匯入相同
    ///
    /// - Parameters:
    ///   - order: 訂單
    ///   - photoPaths: 照片暫存檔的路徑
    /// - Returns: 交給共用模組的訂單
    /// - Throws: 有存不進共用資料庫的值時丟出 `.failed(diagnosticCode:)`
    func stagedOrder(
        _ order: LedgerOrder,
        photoPaths: [String]
    ) throws(SharedLedgerError) -> KotlinReference<SharedData.StagedOrder> {
        let record = LegacyOrder(OrderRecord(order: order))
        return KotlinReference(
            SharedData.StagedOrder(
                order: try LegacyRecordConverter().convert(record),
                stagedPhotoPaths: photoPaths
            )
        )
    }
}
