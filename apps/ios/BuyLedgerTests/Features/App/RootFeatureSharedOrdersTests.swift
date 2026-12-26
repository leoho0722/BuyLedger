//
//  RootFeatureSharedOrdersTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 `TestStore` 驗證訂單載入與儲存時，開團的訂單投影如何同步
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct RootFeatureSharedOrdersTests {

    /// 驗證收到載入回應時，共用的訂單資料與開團頁的訂單在同一次回應中更新
    @Test
    func orders_收到載入回應_同次更新開團投影() async {
        // Given
        let loaded = [LedgerOrder.fixture(id: "O1", date: TestEnvironment.fixedNow)]
        let initial = RootFeatureTestSupport.makeIsolatedRootState()
        let store = TestStore(initialState: initial) {
            RootFeature()
        }

        let outcome = OrdersLoadFeature.Outcome(orders: .success(loaded), sequence: 0)

        // When
        await store.send(.orders(.load(.loadResponse(outcome)))) {
            $0.orders.$orders.withLock {
                $0 = loaded
            }
            $0.orders.load.$hasLoaded.withLock {
                $0 = true
            }
            $0.campaigns.$orders.withLock {
                $0 = loaded
            }
        }
        await store.receive(\.orders.load.delegate.contentApplied)

        // Then
        #expect(store.state.orders.orders == loaded)
        #expect(store.state.campaigns.orders == loaded)
    }

    /// 驗證載入失敗時，訂單的載入狀態在同一次回應中改為失敗並帶著訊息
    @Test
    func orders_收到載入失敗_同次更新載入狀態() async {
        // Given
        let initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.orders.load.$isLoading.withLock {
            $0 = true
        }
        let error = PersistenceError.fetchFailed(
            underlying: TestErrors.makeUnderlyingError(message: "read")
        )
        let outcome = OrdersLoadFeature.Outcome(orders: .failure(error), sequence: 0)
        let store = TestStore(initialState: initial) {
            RootFeature()
        }

        // When
        await store.send(.orders(.load(.loadResponse(outcome)))) {
            $0.orders.load.$isLoading.withLock {
                $0 = false
            }
            $0.orders.load.$errorMessage.withLock {
                $0 = "orders.general.message.ordersLoadedTry"
            }
        }

        // Then
        await store.receive(\.orders.load.delegate.loadFailed)
        await store.finish()
        #expect(store.state.orders.loadState == .failed("orders.general.message.ordersLoadedTry"))
    }

    /// 驗證儲存成功時，共用的訂單換成儲存後的版本，並在同一次回應中更新開團頁的訂單
    @Test
    func orders_收到儲存成功回應_同次更新開團投影() async {
        // Given
        let original = LedgerOrder.fixture(id: "O1", date: TestEnvironment.fixedNow)
        let saved = LedgerOrder.fixture(id: "O1", date: TestEnvironment.fixedNow, notes: "已儲存")
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.orders.$orders.withLock {
            $0 = [original]
        }
        initial.campaigns.$orders.withLock {
            $0 = [original]
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        }

        let result = OrderDraft.WriteResult(
            order: saved,
            base: original,
            shouldWritePhotos: false
        )

        // When
        await store.send(.orders(.writes(.saveResponse(draft: result, result: .success(()))))) {
            $0.orders.$orders.withLock {
                $0 = [saved]
            }
            $0.campaigns.$orders.withLock {
                $0 = [saved]
            }
        }

        // Then
        await store.receive(\.orders.writes.delegate, .saved(id: "O1", isNewOrder: false))
        await store.finish()
        #expect(store.state.orders.orders == [saved])
        #expect(store.state.campaigns.orders == [saved])
    }
}
