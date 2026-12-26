//
//  MockFxStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 匯率頁 Store 工廠的替身，handle 顯示固定內容
@MainActor
final class MockFxStoreFactory: MockStoreFactory<
    FxViewState,
    any SharedPresentation.fx.FxIntent,
    Never
> {}

// MARK: - Computed Properties

extension MockFxStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: FxStoreFactory {
        FxStoreFactory(make: {
            MainActor.assumeIsolated {
                self.makeHandle()
            }
        })
    }
}

// MARK: - Internal Method

extension MockFxStoreFactory {

    /// 建立一個顯示固定內容的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        makeHandle(showing: .sample)
    }
}
