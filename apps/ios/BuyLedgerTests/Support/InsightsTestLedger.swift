//
//  InsightsTestLedger.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import BuyLedgerShared
import Foundation

@testable import BuyLedger

/// 使用分析頁共用 Store 的測試寫入資料的共用資料庫
struct InsightsTestLedger {

    // MARK: - Properties

    /// 共用物件
    private let environment: KotlinReference<SharedEnvironment>

    // MARK: - Init

    /// 指定讀寫的對象
    ///
    /// - Parameter environment: 共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.environment = environment
    }
}

// MARK: - Internal Method

extension InsightsTestLedger {

    /// 把開團與訂單依序寫進共用資料庫
    ///
    /// - Parameters:
    ///   - orders: 要寫入的訂單
    ///   - campaigns: 要寫入的開團，允許名稱相同
    /// - Throws: 寫入失敗時丟出錯誤
    func save(orders: [LedgerOrder], campaigns: [Campaign] = []) async throws {
        try await SharedCampaignTestAccess(environment: environment).importCampaigns(campaigns)
        let orderAccess = SharedOrderTestAccess(
            environment: environment,
            makeUUID: { UUID() }
        )
        for order in orders {
            try await orderAccess.putOrder(order)
        }
    }
}
