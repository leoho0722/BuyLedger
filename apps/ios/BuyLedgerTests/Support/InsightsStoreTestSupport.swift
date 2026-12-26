//
//  InsightsStoreTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport

@testable import BuyLedger

/// 使用分析頁共用 Store 的測試共用的資料準備與等待
///
/// - Note: 等不到結果時串流不會結束，使用的 suite 要設時間上限
@MainActor
enum InsightsStoreTestSupport {}

// MARK: - Internal Method

extension InsightsStoreTestSupport {

    /// 把開團與訂單依序寫進共用資料庫
    ///
    /// - Parameters:
    ///   - orders: 要寫入的訂單
    ///   - campaigns: 要寫入的開團
    ///   - environment: 共用物件
    /// - Throws: 寫入失敗時丟出錯誤
    static func save(
        orders: [LedgerOrder],
        campaigns: [Campaign] = [],
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let campaignService = SharedCampaignTestAccess(environment: environment).service
        for campaign in campaigns {
            try await campaignService.saveCampaign(campaign)
        }
        let orderService = SharedOrderTestAccess(
            environment: environment,
            makeUUID: { UUID() }
        ).service
        for order in orders {
            try await orderService.createOrder(order)
        }
    }

    /// 等到讀取有結果而且指定期間的統計算完，數值讀不懂時測試失敗
    ///
    /// - Parameters:
    ///   - facade: 分析頁的共用 Store
    ///   - range: 要等的趨勢期間
    /// - Returns: 指定期間的統計、空狀態或失敗；串流提早結束時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    static func settledContent(
        of facade: SharedPresentation.insights.InsightsStoreFacade,
        range: InsightsDateRange = .twelveMonths
    ) async throws -> InsightsViewState.Content? {
        for try await state in facade.state.asAsyncSequence() {
            let content = InsightsViewState(state, reader: .failingOnUnreadable).content
            switch content {
            case .loading:
                continue

            case .analytics(let analytics) where analytics.range != range:
                continue

            case .failed, .empty, .analytics:
                return content
            }
        }
        return nil
    }

    /// 等到指定期間的統計算完
    ///
    /// - Parameters:
    ///   - facade: 分析頁的共用 Store
    ///   - range: 要等的趨勢期間
    /// - Returns: 指定期間的統計；沒有訂單或讀取失敗時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    static func settledAnalytics(
        of facade: SharedPresentation.insights.InsightsStoreFacade,
        range: InsightsDateRange = .twelveMonths
    ) async throws -> InsightsAnalytics? {
        guard case .analytics(let analytics) = try await settledContent(
            of: facade,
            range: range
        ) else {
            return nil
        }
        return analytics
    }
}
