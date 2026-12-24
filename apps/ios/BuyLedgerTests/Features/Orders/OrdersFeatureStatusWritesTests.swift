//
//  OrdersFeatureStatusWritesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import SwiftUI
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 TestStore 逐步驗證訂單狀態變更、批次寫入與失敗後的重試
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct OrdersFeatureStatusWritesTests {

    // spectra-scenario: order-batch-status-update / Single persistence for a multi-order batch
    /// 驗證批次改為 `arrived` 時，已是該狀態的訂單不寫入，其餘訂單一次寫完，並離開多選模式
    @Test
    func list_批次更新多筆訂單_跳過相同狀態並離開選取() async {
        // Given
        let orders = [
            OrdersFeatureTestSupport.makeOrder(id: "O1", categories: ["beauty"], status: .shipping),
            OrdersFeatureTestSupport.makeOrder(id: "O2", categories: ["beauty"], status: .arrived),
            OrdersFeatureTestSupport.makeOrder(id: "O3", categories: ["snacks"], status: .shipping),
        ]
        var initial = OrdersFeature.State(orders: orders)
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.list.isSelecting = true
        initial.list.selectedOrderIDs = ["O1", "O2", "O3"]
        let requestedOrders = LockIsolated<[[SeenOrder]]>([])
        let requestedStatuses = LockIsolated<[OrderStatus]>([])
        let expectedOrders = [
            OrdersFeatureTestSupport.withStatus(orders[0], status: .arrived),
            orders[1],
            OrdersFeatureTestSupport.withStatus(orders[2], status: .arrived),
        ]
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.updateStatus = { seenOrders, status in
                requestedOrders.withValue {
                    $0.append(seenOrders)
                }
                requestedStatuses.withValue {
                    $0.append(status)
                }
                return [expectedOrders[0], expectedOrders[2]]
            }
        }

        // When
        await store.send(.list(.view(.batchStatusChanged(.arrived)))) {
            $0.list.isSelecting = false
            $0.list.selectedOrderIDs = []
        }

        // Then
        await store.receive(\.list.delegate.requested) {
            $0.$orders.withLock {
                $0 = expectedOrders
            }
        }
        await store.receive(\.writes.batchStatusChangeRequested) {
            $0.writes.pendingWriteCounts = ["O1": 1, "O3": 1]
        }
        await store.receive(\.writes.batchStatusResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        #expect(
            requestedOrders.value == [[
                SeenOrder(id: "O1", status: .shipping),
                SeenOrder(id: "O3", status: .shipping),
            ]]
        )
        #expect(requestedStatuses.value == [.arrived])
    }

    /// 驗證把訂單直接改為 `merged` 會被拒絕，寫入失敗提示以 alert 呈現，訂單維持原狀
    @Test
    func list_目標為已合併_拒絕寫入並呈現失敗() async {
        // Given
        let original = LedgerOrder.fixture(id: "O1", status: .confirmed)
        let writeFailureAlert = OrdersPresentationFeatureTestSupport.failureNotice(
            "orders.general.message.orderStatusUpdated"
        )
        let store = TestStore(initialState: OrdersFeature.State(orders: [original])) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.delegate(.requested(.changeStatus(id: "O1", status: .merged)))))

        // Then
        await store.receive(\.writes.statusChangeRequested)
        await store.receive(\.writes.delegate, .failed(.mergedStatusRejected))
        await store.receive(\.presentation.noticeRequested, writeFailureAlert) {
            $0.presentation.notice = writeFailureAlert
        }
        await store.finish()
        #expect(store.state.orders == [original])
    }

    /// 驗證已合併的來源訂單改為 `confirmed` 時，以一次 `updateStatus` 帶畫面上的已合併狀態與目標狀態寫入，
    /// 列表更新為新狀態
    @Test
    func list_合併來源訂單改回一般狀態_成功儲存() async {
        // Given
        let source = OrdersFeatureTestSupport.makeOrder(
            id: "source",
            categories: ["beauty"],
            status: .merged
        )
        var state = OrdersFeature.State(orders: [source])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        let requestedOrders = LockIsolated<[[SeenOrder]]>([])
        let requestedStatuses = LockIsolated<[OrderStatus]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.updateStatus = { seenOrders, status in
                requestedOrders.withValue {
                    $0.append(seenOrders)
                }
                requestedStatuses.withValue {
                    $0.append(status)
                }
                return [OrdersFeatureTestSupport.withStatus(source, status: .confirmed)]
            }
        }

        // When
        await store.send(
            .list(.delegate(.requested(.changeStatus(id: "source", status: .confirmed))))
        )

        // Then
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts = ["source": 1]
            $0.$orders.withLock {
                $0[0] = OrdersFeatureTestSupport.withStatus(source, status: .confirmed)
            }
        }
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        #expect(requestedOrders.value == [[SeenOrder(id: "source", status: .merged)]])
        #expect(requestedStatuses.value == [.confirmed])
        await store.finish()
    }

    // spectra-scenario: order-write-ordering / Failed single status change leaves the order untouched
    /// 驗證狀態寫入失敗時，列表維持原狀態，並以 alert 呈現寫入失敗提示
    @Test
    func list_狀態寫入失敗_資料不變並呈現失敗提示() async {
        // Given
        let original = OrdersFeatureTestSupport.makeOrder(
            id: "O1",
            categories: ["beauty"],
            status: .shipping
        )
        let writeFailureAlert = OrdersPresentationFeatureTestSupport.failureNotice(
            "orders.general.message.orderStatusUpdated"
        )
        var initial = OrdersFeature.State(orders: [original])
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        let failingUpdate: OrderService.UpdateStatus = { _, _ throws(OrderError) in
            throw .storage(
                .saveFailed(underlying: TestErrors.makeUnderlyingError(message: "boom"))
            )
        }
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.updateStatus = failingUpdate
        }

        // When
        await store.send(.list(.delegate(.requested(.changeStatus(id: "O1", status: .arrived)))))

        // Then
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts = ["O1": 1]
        }
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate, .failed(.status))
        await store.receive(\.presentation.noticeRequested, writeFailureAlert) {
            $0.presentation.notice = writeFailureAlert
        }
        await store.finish()
        #expect(store.state.orders == [original])
    }

    /// 驗證狀態寫入失敗並關閉提示後，下一次寫入成功時，列表更新為已抵達
    ///
    /// - Note: 首輪失敗與關閉提示不留下任何狀態，Given 即為失敗並關閉後的狀態
    /// - Note: 首輪失敗的結果由 `list_狀態寫入失敗_資料不變並呈現失敗提示` 守
    @Test
    func list_狀態寫入失敗後再次成功_更新為新狀態() async {
        // Given
        let original = OrdersFeatureTestSupport.makeOrder(
            id: "O1",
            categories: ["beauty"],
            status: .shipping
        )
        var initial = OrdersFeature.State(orders: [original])
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.updateStatus = { _, _ in
                [OrdersFeatureTestSupport.withStatus(original, status: .arrived)]
            }
        }

        // When
        await store.send(.list(.delegate(.requested(.changeStatus(id: "O1", status: .arrived)))))

        // Then
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts = ["O1": 1]
            $0.$orders.withLock {
                $0[0] = OrdersFeatureTestSupport.withStatus(original, status: .arrived)
            }
        }
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        #expect(store.state.orders.first?.status == .arrived)
        await store.finish()
    }
}
