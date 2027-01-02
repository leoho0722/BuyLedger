//
//  InsightsStoreReader.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import BuyLedgerSharedPresentation
import KotlinCoroutineSupport

@testable import BuyLedger

/// 等待並讀出分析頁共用 Store 的統計
///
/// - Note: 等不到結果時串流不會結束，使用的 suite 要設時間上限
@MainActor
struct InsightsStoreReader {

    // MARK: - Properties

    /// 分析頁的共用 Store
    private let store: SharedPresentation.insights.InsightsStore

    // MARK: - Init

    /// 指定讀寫的對象
    ///
    /// - Parameter store: 分析頁的共用 Store
    init(store: SharedPresentation.insights.InsightsStore) {
        self.store = store
    }
}

// MARK: - Internal Method

extension InsightsStoreReader {

    /// 等到讀取有結果而且指定期間的統計算完，數值讀不懂時測試失敗
    ///
    /// - Parameter range: 要等的趨勢期間
    /// - Returns: 指定期間的統計、空狀態或失敗；串流提早結束時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    func settledContent(
        range: InsightsDateRange = .twelveMonths
    ) async throws -> InsightsViewState.Content? {
        for try await state in store.state.asAsyncSequence() {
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
    /// - Parameter range: 要等的趨勢期間
    /// - Returns: 指定期間的統計；沒有訂單或讀取失敗時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    func settledAnalytics(
        range: InsightsDateRange = .twelveMonths
    ) async throws -> InsightsAnalytics? {
        guard case .analytics(let analytics) = try await settledContent(range: range) else {
            return nil
        }
        return analytics
    }
}
