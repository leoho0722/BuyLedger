//
//  OrderMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared

/// 比較兩個資料庫讀取訂單的結果，只用在資料遷移的比對
struct OrderMirror: Sendable {

    // MARK: - Properties

    /// 兩個資料庫的訂單讀取
    let pair: MirroredPair<Reads>
}

// MARK: - Nested Types

extension OrderMirror {

    /// 一個資料庫要比較的讀取
    struct Reads: Sendable {

        /// 讀取全部訂單
        let fetchOrders: OrderService.FetchOrders
    }
}

// MARK: - Init

extension OrderMirror {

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
        let legacy = OrderService.swiftData(database: database)
        let shared = SharedOrderReader(environment: environment)
        pair = MirroredPair(
            legacy: Reads(fetchOrders: legacy.fetchOrders),
            shared: Reads(fetchOrders: shared.fetchOrders),
            mirroring: mirroring
        )
    }
}

// MARK: - Computed Properties

extension OrderMirror {

    /// 比較兩個資料庫讀取結果的探針
    var readProbes: [LedgerReadProbe] {
        [
            pair.readProbe("fetchOrders", describing: { ReturnedContent(orders: $0) }) {
                reads throws(PersistenceError) in
                try await reads.fetchOrders()
            },
        ]
    }
}
