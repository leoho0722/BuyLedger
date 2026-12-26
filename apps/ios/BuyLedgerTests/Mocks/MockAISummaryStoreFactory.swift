//
//  MockAISummaryStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// AI 摘要 Store 工廠的替身，另外記下收到的要求，handle 停在產生中
@MainActor
final class MockAISummaryStoreFactory: MockStoreFactory<
    AISummaryViewState,
    any SharedPresentation.aisummary.AiSummaryIntent,
    AISummaryViewOutput
> {

    // MARK: - Properties

    /// 依建立順序，經工廠要求產生的摘要
    private(set) var requests: [AISummaryStoreFactory.Request] = []
}

// MARK: - Computed Properties

extension MockAISummaryStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: AISummaryStoreFactory {
        AISummaryStoreFactory(make: { request in
            MainActor.assumeIsolated {
                self.requests.append(request)
                return self.makeHandle()
            }
        })
    }
}

// MARK: - Internal Method

extension MockAISummaryStoreFactory {

    /// 建立一個停在產生中的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        makeHandle(showing: AISummaryViewState(summaryText: "", phase: .streaming))
    }
}
