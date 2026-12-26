//
//  OrdersPresentationFeatureAISummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `OrdersPresentationFeature` 的單元測試，涵蓋 AI 摘要的關閉要求與它持有的共用 Store
@MainActor
struct OrdersPresentationFeatureAISummaryTests {

    /// 驗證摘要的關閉要求轉成呈現子層的事件，清空目的地並標記表單關閉中
    @Test("摘要要求關閉時清空目的地並標記關閉中")
    func destination_摘要要求關閉_清空目的地並標記關閉中() async {
        // Given
        let factory = MockAISummaryStoreFactory()
        let initial = OrdersPresentationFeatureTestSupport.makeState(
            destination: makeSummary(factory)
        )
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.destination(.presented(.aiSummary(.delegate(.closeRequested)))))

        // Then
        await store.receive(\.aiSummaryCloseRequested) {
            $0.destination = nil
            $0.queue.isFormClosing = true
        }
        await store.finish()
    }

    /// 驗證摘要已經關閉後才到達的關閉要求沒有作用，不會關掉後來呈現的表單
    ///
    /// - Parameter isEditPresented: 是否已經改為呈現編輯表單
    @Test("摘要不在畫面上時關閉要求沒有作用", arguments: [false, true])
    func aiSummaryCloseRequested_摘要不在畫面上_沒有作用(isEditPresented: Bool) async {
        // Given
        let destination: OrdersPresentationFeature.Destination.State? = isEditPresented
            ? .edit(OrdersPresentationFeatureTestSupport.editState())
            : nil
        let store = TestStore(
            initialState: OrdersPresentationFeatureTestSupport.makeState(destination: destination)
        ) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.aiSummaryCloseRequested)

        // Then
        #expect(store.state.destination == destination)
        #expect(store.state.queue.isFormClosing == false)
    }

    /// 驗證移除摘要時補送的關閉要求，和收到 `.delegate` 時轉成同一個事件
    ///
    /// - Throws: 沒有列出摘要的 Store 時由 `#require` 丟出
    @Test("移除摘要時補送的關閉要求和 delegate 轉成同一個事件")
    func sharedStores_移除時還有關閉要求_補送相同的事件() throws {
        // Given
        let factory = MockAISummaryStoreFactory()
        let state = OrdersPresentationFeatureTestSupport.makeState(
            destination: makeSummary(factory)
        )
        factory.pendingOutputs = [.closeRequested]
        let entry = try #require(state.sharedStores(embed: { $0 }).first)

        // When
        let actions = entry.finish()

        // Then
        #expect(actions.map { $0.is(\.aiSummaryCloseRequested) } == [true])
        #expect(factory.closeCounts == [1])
    }

    /// 驗證呈現中與等待呈現的目的地都列出共用 Store，呈現中的在前
    @Test("呈現中與等待呈現的摘要都列入共用 Store")
    func sharedStores_呈現中與等待呈現都有摘要_依序列出() {
        // Given
        let factory = MockAISummaryStoreFactory()
        let state = OrdersPresentationFeatureTestSupport.makeState(
            destination: makeSummary(factory),
            queue: OrdersPresentationQueue(pendingMergeConfirmation: makeSummary(factory))
        )

        // When
        let stores = state.sharedStores(embed: { $0 })

        // Then
        #expect(stores.map(\.id) == factory.handles.map(\.id))
        #expect(stores.count == 2)
    }

    /// 驗證編輯、合併與 alert 沒有共用 Store
    @Test("編輯、合併與 alert 沒有共用 Store")
    func sharedStores_其他目的地_沒有共用Store() {
        // Given
        let destinations: [OrdersPresentationFeature.Destination.State] = [
            .edit(OrdersPresentationFeatureTestSupport.editState()),
            OrdersPresentationFeatureTestSupport.mergeDestination(),
            .alert(OrdersPresentationFeatureTestSupport.aiDisabledAlert()),
        ]

        // When
        let stores = destinations.flatMap { destination in
            OrdersPresentationFeatureTestSupport.makeState(destination: destination)
                .sharedStores(embed: { $0 })
        }

        // Then
        #expect(stores.isEmpty)
    }
}

// MARK: - Private Method

private extension OrdersPresentationFeatureAISummaryTests {

    /// 建立持有新 handle 的摘要目的地
    ///
    /// - Parameter factory: 建立 handle 並記下關閉次數的替身
    /// - Returns: AI 摘要的目的地
    func makeSummary(
        _ factory: MockAISummaryStoreFactory
    ) -> OrdersPresentationFeature.Destination.State {
        .aiSummary(OrdersPresentationFeature.AISummaryElement.State(handle: factory.makeHandle()))
    }
}
