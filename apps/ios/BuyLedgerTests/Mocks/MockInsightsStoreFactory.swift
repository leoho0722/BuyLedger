//
//  MockInsightsStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 分析頁 Store 工廠的替身，handle 停在載入中
@MainActor
final class MockInsightsStoreFactory: MockStoreFactory<
    InsightsViewState,
    any SharedPresentation.insights.InsightsIntent,
    InsightsViewOutput
> {}

// MARK: - Computed Properties

extension MockInsightsStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: InsightsStoreFactory {
        InsightsStoreFactory(make: {
            MainActor.assumeIsolated {
                self.makeHandle()
            }
        })
    }
}

// MARK: - Internal Method

extension MockInsightsStoreFactory {

    /// 建立一個停在載入中的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        makeHandle(showing: InsightsViewState(selectedRange: .twelveMonths, content: .loading))
    }
}
