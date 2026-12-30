//
//  OrderListTestLedger.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import BuyLedgerShared
import Foundation

@testable import BuyLedger

/// 使用訂單清單共用 Store 的測試讀寫的共用資料庫
///
/// - Note: 等不到結果時不會返回，使用的 suite 要設時間上限
@MainActor
struct OrderListTestLedger {

    // MARK: - Properties

    /// 要寫入的訂單
    private let orders: [LedgerOrder]

    /// 要寫入的開團
    private let campaigns: [Campaign]

    // MARK: - Init

    /// 指定要寫入的資料
    ///
    /// - Parameters:
    ///   - orders: 要寫入的訂單
    ///   - campaigns: 要寫入的開團
    init(orders: [LedgerOrder], campaigns: [Campaign] = []) {
        self.orders = orders
        self.campaigns = campaigns
    }
}

// MARK: - Internal Method

extension OrderListTestLedger {

    /// 建立有這些資料的共用資料庫，等清單讀完訂單後執行測試，結束時關閉
    ///
    /// 現在時間固定是台北時間 2026-04-30 08:00
    ///
    /// - Parameter body: 使用清單的測試，另外收到同一個資料庫的訂單讀寫
    /// - Throws: 建立資料庫、寫入資料、`body` 或關閉資料庫失敗時丟出錯誤
    func withLoadedList(
        _ body: @MainActor (
            OrderListStoreFactory.Handle,
            SharedOrderTestAccess
        ) async throws -> Void
    ) async throws {
        try await SharedTestLedger(
            clockEpochMillis: 1_777_507_200_000
        ).withEnvironment { environment in
            let campaignAccess = SharedCampaignTestAccess(environment: environment)
            for campaign in campaigns {
                try await campaignAccess.putCampaign(campaign)
            }
            let orderAccess = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            )
            try await orderAccess.putOrders(orders)
            let handle = OrderListStoreFactory.live(environment: environment).make()
            await handle.host.waitUntil { $0.loadState == .loaded }
            try await body(handle, orderAccess)
            _ = handle.close()
        }
    }
}
