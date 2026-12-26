//
//  LedgerWriteBack.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData

/// 把共用資料庫提交的寫入，依種類在 SwiftData 重做一次
struct LedgerWriteBack: Sendable {

    // MARK: - Properties

    /// 重做訂單的寫入
    private let orders: OrderWriteBack

    /// 重做開團的寫入
    private let campaigns: CampaignWriteBack

    /// 重做主檔的寫入
    private let lookups: LookupWriteBack

    // MARK: - Init

    /// 以 SwiftData 的資料庫建立
    ///
    /// - Parameter database: 要寫入的資料庫
    init(database: any BuyLedgerDatabaseProtocol) {
        orders = OrderWriteBack(database: database)
        campaigns = CampaignWriteBack(database: database)
        lookups = LookupWriteBack(database: database)
    }
}

// MARK: - Internal Method

extension LedgerWriteBack {

    /// 重做一筆寫入
    ///
    /// - Parameter operation: 共用資料庫提交的寫入
    /// - Returns: 重做的結果
    func replay(_ operation: any SharedData.WriteBackOperation) async -> MirroredWriteOutcome {
        switch operation.sealedType() {
        case .orderWriteBackOperation(let operation):
            return await orders.replay(operation.value)

        case .campaignWriteBackOperation(let operation):
            return await campaigns.replay(operation.value)

        case .lookupWriteBackOperation(let operation):
            return await lookups.replay(operation.value)
        }
    }
}
