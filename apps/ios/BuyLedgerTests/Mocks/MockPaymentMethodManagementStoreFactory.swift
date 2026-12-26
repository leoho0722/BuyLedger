//
//  MockPaymentMethodManagementStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 付款方式管理頁 Store 工廠的替身，handle 顯示固定內容
@MainActor
final class MockPaymentMethodManagementStoreFactory: MockStoreFactory<
    PaymentMethodManagementViewState,
    any SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent,
    Never
> {}

// MARK: - Computed Properties

extension MockPaymentMethodManagementStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: PaymentMethodManagementStoreFactory {
        PaymentMethodManagementStoreFactory(make: {
            MainActor.assumeIsolated {
                self.makeHandle()
            }
        })
    }
}

// MARK: - Internal Method

extension MockPaymentMethodManagementStoreFactory {

    /// 建立一個顯示固定內容的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        makeHandle(showing: .sample)
    }
}
