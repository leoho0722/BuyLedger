//
//  OrderMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation

/// 依主要來源讀寫訂單，並可以比較兩個資料庫的讀取結果
struct OrderMirror: Sendable {

    // MARK: - Properties

    /// 兩個資料庫的訂單 Service
    let pair: MirroredPair<OrderService>
}

// MARK: - Init

extension OrderMirror {

    /// 以兩個資料庫建立；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - database: SwiftData 的資料庫
    ///   - environment: 共用模組的物件
    ///   - mirroring: 決定主要來源與要求比對的方式
    ///   - makeUUID: 產生照片暫存檔的檔名
    init(
        database: any BuyLedgerDatabaseProtocol,
        environment: KotlinReference<SharedEnvironment>,
        mirroring: LedgerMirroring,
        makeUUID: @escaping @Sendable () -> UUID
    ) {
        let adapter = SharedOrderAdapter(
            environment: environment,
            makeUUID: makeUUID,
            writeRunner: mirroring.writeRunner
        )
        pair = MirroredPair(
            legacy: .swiftData(database: database),
            shared: adapter.service,
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension OrderMirror {

    /// 讀寫都用主要來源的訂單 Service
    var service: OrderService {
        OrderService(
            fetchOrders: { () throws(PersistenceError) in
                try await pair.read { service throws(PersistenceError) in
                    try await service.fetchOrders()
                }
            },
            createOrder: { order throws(OrderError) in
                try await pair.write { service throws(OrderError) in
                    try await service.createOrder(order)
                }
            },
            saveOrder: { order, base throws(OrderError) in
                try await pair.write { service throws(OrderError) in
                    try await service.saveOrder(order, base)
                }
            },
            fetchOrderPhotos: { id throws(PersistenceError) in
                do throws(PersistenceError) {
                    return try await pair.read { service throws(PersistenceError) in
                        try await service.fetchOrderPhotos(id)
                    }
                } catch {
                    // 每日的比對只看照片大小，讀到才知道內容毀損；補回之後使用者重試就讀得到
                    if error.resultCode == SharedLedgerError.photoFileUnreadable.resultCode {
                        await pair.mirroring.requestPhotoRepair(id)
                    }
                    throw error
                }
            },
            saveOrderPersistingPhotos: { order, base throws(OrderError) in
                try await pair.write { service throws(OrderError) in
                    try await service.saveOrderPersistingPhotos(order, base)
                }
            },
            updateStatus: { orders, status throws(OrderError) in
                try await pair.write { service throws(OrderError) in
                    try await service.updateStatus(orders, status)
                }
            },
            updateReceiptStatus: { order, status throws(OrderError) in
                try await pair.write { service throws(OrderError) in
                    try await service.updateReceiptStatus(order, status)
                }
            },
            removeOrder: { id throws(PersistenceError) in
                try await pair.write { service throws(PersistenceError) in
                    try await service.removeOrder(id)
                }
            },
            mergeOrders: { newOrder, sources throws(OrderError) in
                try await pair.write { service throws(OrderError) in
                    try await service.mergeOrders(newOrder, sources)
                }
            }
        )
    }

    /// 比較兩個資料庫讀取結果的探針
    var readProbes: [LedgerReadProbe] {
        [
            pair.readProbe("fetchOrders", describing: { ReturnedContent(orders: $0) }) {
                service throws(PersistenceError) in
                try await service.fetchOrders()
            },
        ]
    }
}
