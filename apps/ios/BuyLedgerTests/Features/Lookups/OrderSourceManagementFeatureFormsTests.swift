//
//  OrderSourceManagementFeatureFormsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `OrderSourceManagementFeature` 的單元測試，以 TestStore 逐步驗證新增表單的開啟與名稱檢查
///
/// - Note: 編輯與改名的整份設定流程由 `OrderSourceEditFormFeatureTests` 與 `OrderSourceManagementFeatureTests` 涵蓋
struct OrderSourceManagementFeatureFormsTests {

    /// 驗證新增表單送出只含空白與換行的名稱時，表單保持開啟，清單也不新增項目
    @Test
    @MainActor
    func destination_新增名稱為空白_表單保持開啟() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = OrderSourceManagementFeature.State()
            initialState.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            let expectedDestination = OrderSourceManagementFeature.Destination.State.add(
                LookupAddFormFeature.State(hasClassification: false)
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(
                .destination(.presented(.add(.view(.saveButtonTapped(name: "  \n", flags: .none)))))
            )

            // Then
            #expect(store.state.destination == expectedDestination)
            #expect(store.state.items.isEmpty)
            await store.finish()
        }
    }
}
