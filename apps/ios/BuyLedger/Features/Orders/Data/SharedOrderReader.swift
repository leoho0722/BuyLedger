//
//  SharedOrderReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData

/// 讀取共用資料庫的訂單，只用在資料遷移的比對
struct SharedOrderReader: Sendable {

    // MARK: - Properties

    /// 共用模組的訂單讀寫
    private let ledger: KotlinReference<SharedData.OrderLedger>

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameter environment: 共用模組的物件
    init(environment: KotlinReference<SharedEnvironment>) {
        ledger = KotlinReference(environment.object.orderLedger())
    }
}

// MARK: - Internal Method

extension SharedOrderReader {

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
}
