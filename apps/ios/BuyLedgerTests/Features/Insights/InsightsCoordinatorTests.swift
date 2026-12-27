//
//  InsightsCoordinatorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `InsightsCoordinator` 的單元測試，涵蓋共用 Store 的壽命與輸出
@MainActor
struct InsightsCoordinatorTests {

    /// 各畫面的 Store 工廠替身
    private let stores = MockAppStoreFactories()

    /// 驗證重複開啟只建立一個 Store，關閉後再開啟才建立新的
    @Test("重複開啟只建立一個 Store，關閉後重新建立")
    func open_重複開啟與關閉_只在關閉後重新建立() {
        // Given
        let coordinator = InsightsCoordinator(
            factory: stores.factories.insights,
            navigate: { _ in }
        )
        coordinator.open()

        // When
        coordinator.open()
        let countBeforeClosing = stores.insights.stores.count
        coordinator.close()
        coordinator.open()

        // Then
        #expect(countBeforeClosing == 1)
        #expect(stores.insights.closeCounts == [1, 0])
        #expect(coordinator.root?.id == stores.insights.stores.last?.handle.id)
    }

    /// 驗證分析的目的地交給根 Coordinator，關閉前還沒取走的也處理一次
    @Test("分析的目的地交給根 Coordinator")
    func receive_分析的輸出_目的地交給根Coordinator() throws {
        // Given
        let destinations = DestinationLog()
        let coordinator = InsightsCoordinator(
            factory: stores.factories.insights,
            navigate: { destinations.append($0) }
        )
        coordinator.open()
        let store = try #require(stores.insights.stores.first)

        // When
        coordinator.receive(.navigate(.ordersOfCategory(categoryName: "美妝")))
        store.emit(.navigate(.allOrders))
        coordinator.close()

        // Then
        #expect(destinations.values == [.ordersOfCategory(categoryName: "美妝"), .allOrders])
        #expect(coordinator.root == nil)
    }
}
