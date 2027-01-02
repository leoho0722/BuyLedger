//
//  DashboardCoordinatorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `DashboardCoordinator` 的單元測試，涵蓋共用 Store 的壽命、輸出與訂單分頁的徽章
@MainActor
@Suite(.timeLimit(.hangLimit))
struct DashboardCoordinatorTests {

    /// 各畫面的 Store 工廠替身
    private let stores = MockAppStoreFactories()

    /// 驗證重複開啟只建立一個 Store，關閉後再開啟才建立新的
    @Test("重複開啟只建立一個 Store，關閉後重新建立")
    func open_重複開啟與關閉_只在關閉後重新建立() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.open()

        // When
        coordinator.open()
        let countBeforeClosing = stores.dashboard.stores.count
        coordinator.close()
        coordinator.open()

        // Then
        #expect(countBeforeClosing == 1)
        #expect(stores.dashboard.closeCounts == [1, 0])
        #expect(coordinator.root?.id == stores.dashboard.stores.last?.handle.id)
    }

    /// 驗證總覽的目的地交給根 Coordinator，關閉前還沒取走的也處理一次
    @Test("總覽的目的地交給根 Coordinator")
    func receive_總覽的輸出_目的地交給根Coordinator() throws {
        // Given
        let destinations = DestinationLog()
        let coordinator = makeCoordinator(navigate: { destinations.append($0) })
        coordinator.open()
        let store = try #require(stores.dashboard.stores.first)

        // When
        coordinator.receive(.navigate(.orderList))
        store.emit(.navigate(.campaignDetail(campaignID: "C1")))
        coordinator.close()

        // Then
        #expect(destinations.values == [.orderList, .campaignDetail(campaignID: "C1")])
        #expect(coordinator.root == nil)
    }

    /// 驗證讀到訂單之前徽章是 0，讀到之後是處理中的訂單數
    @Test("徽章是處理中的訂單數，還沒讀到時是 0")
    func activeOrderCount_讀到訂單前後_由總覽的狀態決定() throws {
        // Given
        let coordinator = makeCoordinator()
        let countWithoutStore = coordinator.activeOrderCount
        coordinator.open()
        let countWhileLoading = coordinator.activeOrderCount

        // When
        stores.dashboard.initialViewState = DashboardViewState(
            content: .overview(.sample),
            activeOrderCount: 7
        )
        coordinator.close()
        coordinator.open()

        // Then
        #expect(countWithoutStore == 0)
        #expect(countWhileLoading == 0)
        #expect(coordinator.activeOrderCount == 7)
    }

    // spectra-scenario: shared-presentation-store / The order count badge follows a change
    /// 驗證總覽不在畫面上時，持續接收仍會更新徽章並處理輸出
    @Test("總覽不在畫面上時仍更新徽章並處理輸出")
    func observe_總覽不在畫面上_更新徽章並處理輸出() async throws {
        // Given
        let destinations = DestinationLog()
        let coordinator = makeCoordinator(navigate: { destinations.append($0) })
        coordinator.open()
        let store = try #require(stores.dashboard.stores.first)
        let observation = Task {
            await coordinator.observe()
        }
        await store.observed.wait()

        // When
        store.show(DashboardViewState(content: .overview(.sample), activeOrderCount: 7))
        store.emit(.navigate(.orderList))

        // Then
        #expect(coordinator.activeOrderCount == 7)
        #expect(destinations.values == [.orderList])
        observation.cancel()
        await observation.value
    }
}

// MARK: - Private Method

private extension DashboardCoordinatorTests {

    /// 建立還沒有共用 Store 的 Coordinator
    ///
    /// - Parameter navigate: 前往其他畫面，預設不處理
    /// - Returns: 受測的 Coordinator
    func makeCoordinator(
        navigate: @escaping @MainActor (AppDestination) -> Void = { _ in }
    ) -> DashboardCoordinator {
        DashboardCoordinator(factory: stores.factories.dashboard, navigate: navigate)
    }
}
