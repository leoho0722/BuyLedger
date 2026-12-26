//
//  MockFeeItemManagementStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 費用項目管理頁 Store 工廠的替身，handle 顯示固定內容
@MainActor
final class MockFeeItemManagementStoreFactory: MockStoreFactory<
    FeeItemManagementViewState,
    any SharedPresentation.lookups.feeitems.FeeItemManagementIntent,
    Never
> {}

// MARK: - Computed Properties

extension MockFeeItemManagementStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: FeeItemManagementStoreFactory {
        FeeItemManagementStoreFactory(make: {
            MainActor.assumeIsolated {
                self.makeHandle()
            }
        })
    }
}

// MARK: - Internal Method

extension MockFeeItemManagementStoreFactory {

    /// 建立一個顯示固定內容的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        makeHandle(showing: .sample)
    }
}
