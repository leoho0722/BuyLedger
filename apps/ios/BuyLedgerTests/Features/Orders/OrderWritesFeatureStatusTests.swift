//
//  OrderWritesFeatureStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `OrderWritesFeature` 的單元測試，以 `TestStore` 逐步驗證狀態變更請求的成功更新與失敗保留
@MainActor
struct OrderWritesFeatureStatusTests {

    // MARK: - Properties

    /// 失敗情境下應維持不變的原訂單
    private let original = OrderWritesFeatureTestSupport.original()

    /// 不參與操作的另一筆訂單
    private let other = OrderWritesFeatureTestSupport.other()

    // spectra-scenario: order-write-ordering / Successful write updates the list
    /// 驗證狀態變更只把畫面上的訂單狀態與目標狀態交給寫入服務；寫入成功的回應以回傳的訂單更新目標訂單，
    /// 其他訂單保留
    @Test
    func statusChangeRequested_寫入成功_成功後更新共用訂單() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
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
        await store.send(.statusChangeRequested(id: "O1", status: .arrived)) {
            $0.pendingWriteCounts = ["O1": 1]
        }

        // Then
        await store.receive(\.statusResponse) {
            $0.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0 = [expected, other]
            }
        }
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(requestedOrders.value == [[SeenOrder(id: "O1", status: .confirmed)]])
        #expect(requestedStatuses.value == [.arrived])
        #expect(initial.orders == [expected, other])
    }

    // spectra-scenario: order-write-ordering / Failed single status change leaves the order untouched
    /// 驗證狀態變更寫入失敗時，共用清單不套用目標狀態，且只回報一次狀態寫入失敗
    @Test
    func statusChangeRequested_寫入失敗_資料不變並回報失敗() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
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
                .saveFailed(underlying: TestErrors.makeUnderlyingError(message: "status"))
            )
        }
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.updateStatus = failingUpdate
        }

        // When
        await store.send(.statusChangeRequested(id: "O1", status: .arrived)) {
            $0.pendingWriteCounts = ["O1": 1]
        }

        // Then
        await store.receive(\.statusResponse) {
            $0.pendingWriteCounts = [:]
        }
        await store.receive(\.delegate, .failed(.status))
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(requestedOrders.value == [[SeenOrder(id: "O1", status: .confirmed)]])
        #expect(requestedStatuses.value == [.arrived])
        #expect(initial.orders == [original, other])
    }
}
