//
//  OrderWriteBack.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData
import Foundation

/// 把共用資料庫提交的訂單寫入，在 SwiftData 重做一次
struct OrderWriteBack: Sendable {

    // MARK: - Properties

    /// 讀取照片檔的方式
    var photoReader = SharedPhotoReader()

    /// 要寫入的 SwiftData 資料庫
    private let database: any BuyLedgerDatabaseProtocol

    /// 只讀寫 SwiftData 的訂單 Service
    private let service: OrderService

    // MARK: - Init

    /// 以 SwiftData 的資料庫建立
    ///
    /// - Parameter database: 要寫入的資料庫
    init(database: any BuyLedgerDatabaseProtocol) {
        self.database = database
        service = .swiftData(database: database)
    }
}

// MARK: - Internal Method

extension OrderWriteBack {

    /// 重做一筆寫入
    ///
    /// - Parameter operation: 共用資料庫提交的寫入
    /// - Returns: 重做的結果；寫入的內容讀不懂，或照片讀不出來時是 `.unknown`，這時 SwiftData 不變
    func replay(
        _ operation: any SharedData.OrderWriteBackOperation
    ) async -> MirroredWriteOutcome {
        do throws(SharedLedgerError) {
            let sealedOperation: SharedData.OrderWriteBackOperation_SealedType =
                operation.sealedType()
            switch sealedOperation {
            case .create(let operation):
                let order = try decode(operation.value.order, photos: operation.value.photos)
                return await MirroredWriteOutcome { () throws(OrderError) in
                    try await service.createOrder(order)
                    return ReturnedContent()
                }

            case .saveOrders(let operation):
                let orders = try operation.value.orders.map { order throws(SharedLedgerError) in
                    try SharedRecordDecoder().decode(order)
                }
                return await MirroredWriteOutcome { () throws(PersistenceError) in
                    try await OrderService.saveCommittedOrders(orders, database: database)
                    return ReturnedContent()
                }

            case .savePersistingPhotos(let operation):
                let order = try decode(operation.value.order, photos: operation.value.photos)
                return await MirroredWriteOutcome { () throws(OrderError) in
                    // SwiftData 不比對編輯前的內容，提交後的訂單同時當成基底
                    try await service.saveOrderPersistingPhotos(order, order)
                    return ReturnedContent()
                }

            case .remove(let operation):
                let id = operation.value.orderId
                return await MirroredWriteOutcome { () throws(PersistenceError) in
                    try await service.removeOrder(id)
                    return ReturnedContent()
                }

            case .merge(let operation):
                let order = try decode(operation.value.order, photos: operation.value.photos)
                let consumedIDs = operation.value.consumedIds
                return await MirroredWriteOutcome { () throws(OrderError) in
                    try await OrderService.mergeCommittedOrders(
                        order,
                        consumedIDs: consumedIDs,
                        database: database
                    )
                    return ReturnedContent()
                }
            }
        } catch {
            return .unknown
        }
    }
}

// MARK: - Private Method

private extension OrderWriteBack {

    /// 轉換訂單並讀出它的照片
    ///
    /// - Parameters:
    ///   - order: 共用模組交出的訂單
    ///   - photos: 訂單的照片檔
    /// - Returns: 帶照片的訂單
    /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`，照片讀不出來時丟出 `.photoFileUnreadable`
    func decode(
        _ order: SharedData.RawOrder,
        photos: [SharedData.photo.PhotoFile]
    ) throws(SharedLedgerError) -> LedgerOrder {
        let decodedOrder = try SharedRecordDecoder().decode(order)
        guard let content = photoReader.readPhotos(photos) else {
            throw .photoFileUnreadable
        }
        return decodedOrder.rebuilt(photos: content)
    }
}
