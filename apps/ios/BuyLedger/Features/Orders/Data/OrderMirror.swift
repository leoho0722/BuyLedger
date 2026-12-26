//
//  OrderMirror.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation

/// 比較兩個資料庫讀取訂單的結果，只用在資料遷移的比對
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
    ///   - mirroring: 決定先讀哪一個資料庫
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
            writeRunner: mirroring.writeRunner,
            requestPhotoRepair: mirroring.requestPhotoRepair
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
