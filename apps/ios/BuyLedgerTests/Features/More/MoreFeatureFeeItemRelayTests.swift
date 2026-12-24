//
//  MoreFeatureFeeItemRelayTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `MoreFeature` 的費用項目管理測試，驗證入口開啟費用項目管理，以及管理功能改寫訂單後的委派轉送
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct MoreFeatureFeeItemRelayTests {

    /// 驗證選取費用項目入口時，更多頁推入費用項目管理，入口對應為費用項目
    @Test
    func entrySelected_選取費用項目入口_推入費用項目管理() async {
        // Given
        let store = TestStore(initialState: MoreFeature.State(appVersion: "1.7.0")) {
            MoreFeature()
        }

        // When
        await store.send(.view(.entrySelected(.feeItems))) {
            $0.path.append(.feeItemManagement(FeeItemManagementFeature.State()))
        }

        // Then
        #expect(store.state.currentEntry == .feeItems)
    }

    /// 驗證費用項目管理改寫訂單後，更多頁把委派原樣轉送給根功能，堆疊保留費用項目管理
    ///
    /// - Throws: 堆疊沒有元素時由 `#require` 丟出測試錯誤
    @Test
    func path_費用項目管理改寫訂單_轉送為費用項目改寫委派() async throws {
        // Given
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(.feeItemManagement(FeeItemManagementFeature.State()))
        let id = try #require(initial.path.ids.first)
        let orders = [LedgerOrder.fixture(id: "A")]
        let store = TestStore(initialState: initial) {
            MoreFeature()
        }

        // When
        await store.send(
            .path(
                .element(
                    id: id,
                    action: .feeItemManagement(.delegate(.feeItemOrdersRewritten(orders)))
                )
            )
        )

        // Then
        await store.receive(\.delegate.feeItemOrdersRewritten, orders)
        #expect(store.state.path.count == 1)
    }
}
