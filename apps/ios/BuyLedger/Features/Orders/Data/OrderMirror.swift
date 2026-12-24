//
//  OrderMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 讓訂單的寫入先後在 SwiftData 與共用資料庫執行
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
    ///   - database: 主要來源的資料庫
    ///   - mirroring: 在共用資料庫重做寫入的方式
    ///   - makeUUID: 產生照片暫存檔的檔名
    init(
        database: any BuyLedgerDatabaseProtocol,
        mirroring: LedgerMirroring,
        makeUUID: @escaping @Sendable () -> UUID
    ) {
        let adapter = SharedOrderAdapter(environment: mirroring.environment, makeUUID: makeUUID)
        pair = MirroredPair(
            primary: .swiftData(database: database),
            secondary: adapter.service,
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension OrderMirror {

    /// 讀取只用主要來源，寫入在兩邊各做一次的訂單 Service
    var service: OrderService {
        OrderService(
            fetchOrders: pair.primary.fetchOrders,
            createOrder: { order throws(OrderError) in
                try await pair.write("createOrder") { service throws(OrderError) in
                    try await service.createOrder(order)
                }
            },
            saveOrder: { order throws(PersistenceError) in
                try await pair.write("saveOrder") { service throws(PersistenceError) in
                    try await service.saveOrder(order)
                }
            },
            saveOrders: { orders throws(PersistenceError) in
                try await pair.write("saveOrders") { service throws(PersistenceError) in
                    try await service.saveOrders(orders)
                }
            },
            fetchOrderPhotos: pair.primary.fetchOrderPhotos,
            saveOrderPersistingPhotos: { order throws(PersistenceError) in
                try await pair.write("saveOrderPersistingPhotos") {
                    service throws(PersistenceError) in
                    try await service.saveOrderPersistingPhotos(order)
                }
            },
            removeOrder: { id throws(PersistenceError) in
                try await pair.write("removeOrder") { service throws(PersistenceError) in
                    try await service.removeOrder(id)
                }
            },
            mergeOrders: { newOrder, consumedIDs throws(OrderError) in
                try await pair.write("mergeOrders") { service throws(OrderError) in
                    try await service.mergeOrders(newOrder, consumedIDs)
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
