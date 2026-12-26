//
//  MockCustomersStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 客戶頁 Store 工廠的替身，handle 停在載入中
@MainActor
final class MockCustomersStoreFactory: MockStoreFactory<
    CustomersViewState,
    any SharedPresentation.customers.CustomersIntent,
    CustomersViewOutput
> {}

// MARK: - Computed Properties

extension MockCustomersStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: CustomersStoreFactory {
        CustomersStoreFactory(make: {
            MainActor.assumeIsolated {
                self.makeHandle()
            }
        })
    }
}

// MARK: - Internal Method

extension MockCustomersStoreFactory {

    /// 建立一個停在載入中的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        makeHandle(showing: CustomersViewState(content: .loading))
    }
}
