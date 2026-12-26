//
//  OrderWritesFeatureBatchDeleteTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `OrderWritesFeature` 的單元測試，以 `TestStore` 逐步驗證批次狀態變更與刪除請求的成功更新與失敗保留
@MainActor
struct OrderWritesFeatureBatchDeleteTests {

    // MARK: - Properties

    /// 失敗情境下應維持不變的原訂單
    private let original = OrderWritesFeatureTestSupport.original()

    /// 不參與操作的另一筆訂單
    private let other = OrderWritesFeatureTestSupport.other()

    // spectra-scenario: order-batch-status-update / Single persistence for a multi-order batch
    // spectra-scenario: order-batch-status-update / A selected order was deleted in the meantime
    /// 驗證批次狀態變更以一次 `updateStatus` 帶各筆畫面上的狀態與目標狀態，回應依回傳的訂單更新共用清單，
    /// 沒有回傳的訂單視為已刪除，不插入清單也不回報失敗
    @Test
    func batchStatusChangeRequested_寫入成功_依編號更新現有訂單() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        let seenOrders = [
            SeenOrder(id: "O1", status: .confirmed),
            SeenOrder(id: "MISSING", status: .confirmed),
        ]
        let expected = LedgerOrder.fixture(id: "O1", status: .arrived, categories: ["美妝"])
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let requestedOrders = LockIsolated<[[SeenOrder]]>([])
        let requestedStatuses = LockIsolated<[OrderStatus]>([])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.updateStatus = { orders, status in
                observedOrders.withValue {
                    $0.append(sharedOrders.wrappedValue)
                }
                requestedOrders.withValue {
                    $0.append(orders)
                }
                requestedStatuses.withValue {
                    $0.append(status)
                }
                return [expected]
            }
        }

        // When
        await store.send(.batchStatusChangeRequested(orders: seenOrders, status: .arrived)) {
            $0.pendingWriteCounts = ["O1": 1, "MISSING": 1]
        }

        // Then
        await store.receive(\.batchStatusResponse) {
            $0.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0[0] = expected
            }
        }
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(requestedOrders.value == [seenOrders])
        #expect(requestedStatuses.value == [.arrived])
        #expect(initial.orders == [expected, other])
    }

    // spectra-scenario: order-batch-status-update / Failed batch changes nothing
    /// 驗證批次寫入失敗時，共用清單維持原值、不套用任何變更，並回報批次狀態變更失敗
    @Test
    func batchStatusChangeRequested_寫入失敗_整批不變並回報失敗() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        let seenOrders = [
            SeenOrder(id: "O1", status: .confirmed),
            SeenOrder(id: "OTHER", status: .shipping),
        ]
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let requestedOrders = LockIsolated<[[SeenOrder]]>([])
        let requestedStatuses = LockIsolated<[OrderStatus]>([])
        let failingUpdate: OrderService.UpdateStatus = { orders, status throws(OrderError) in
            observedOrders.withValue {
                $0.append(sharedOrders.wrappedValue)
            }
            requestedOrders.withValue {
                $0.append(orders)
            }
            requestedStatuses.withValue {
                $0.append(status)
            }
            throw .storage(
                .saveFailed(underlying: TestErrors.makeUnderlyingError(message: "batch"))
            )
        }
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.updateStatus = failingUpdate
        }

        // When
        await store.send(.batchStatusChangeRequested(orders: seenOrders, status: .arrived)) {
            $0.pendingWriteCounts = ["O1": 1, "OTHER": 1]
        }

        // Then
        await store.receive(\.batchStatusResponse) {
            $0.pendingWriteCounts = [:]
        }
        await store.receive(\.delegate, .failed(.batchStatus))
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(requestedOrders.value == [seenOrders])
        #expect(requestedStatuses.value == [.arrived])
        #expect(initial.orders == [original, other])
    }

    /// 驗證刪除寫入成功後才移除共用清單中的目標訂單，並通知訂單已刪除
    @Test
    func deleteRequested_刪除成功_移除訂單並通知容器() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let calls = LockIsolated<[String]>([])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.removeOrder = { id in
                observedOrders.withValue {
                    $0.append(sharedOrders.wrappedValue)
                }
                calls.withValue {
                    $0.append(id)
                }
            }
        }

        // When
        await store.send(.deleteRequested("O1")) {
            $0.pendingWriteCounts = ["O1": 1]
        }

        // Then
        await store.receive(\.deleteResponse) {
            $0.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0 = [other]
            }
        }
        await store.receive(\.delegate, .deleted("O1"))
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(calls.value == ["O1"])
        #expect(initial.orders == [other])
    }

    /// 驗證刪除寫入失敗時，共用清單保留原訂單，並回報刪除失敗
    @Test
    func deleteRequested_刪除失敗_保留訂單並回報失敗() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let calls = LockIsolated<[String]>([])
        let failingDelete: OrderService.RemoveOrder = { id throws(PersistenceError) in
            observedOrders.withValue {
                $0.append(sharedOrders.wrappedValue)
            }
            calls.withValue {
                $0.append(id)
            }
            throw .saveFailed(underlying: TestErrors.makeUnderlyingError(message: "delete"))
        }
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.removeOrder = failingDelete
        }

        // When
        await store.send(.deleteRequested("O1")) {
            $0.pendingWriteCounts = ["O1": 1]
        }

        // Then
        await store.receive(\.deleteResponse) {
            $0.pendingWriteCounts = [:]
        }
        await store.receive(\.delegate, .failed(.delete))
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(calls.value == ["O1"])
        #expect(initial.orders == [original, other])
    }
}
