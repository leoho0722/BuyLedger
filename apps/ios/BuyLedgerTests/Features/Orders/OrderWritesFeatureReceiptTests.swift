//
//  OrderWritesFeatureReceiptTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `OrderWritesFeature` 的單元測試，以 `TestStore` 逐步驗證收款狀態切換請求的成功更新與失敗保留
@MainActor
struct OrderWritesFeatureReceiptTests {

    // MARK: - Properties

    /// 失敗情境下應維持不變的原訂單
    private let original = OrderWritesFeatureTestSupport.original()

    /// 不參與操作的另一筆訂單
    private let other = OrderWritesFeatureTestSupport.other()

    // spectra-scenario: order-write-ordering / Successful write updates the list
    /// 驗證收款切換只把畫面上的訂單與目標收款狀態交給寫入服務，服務尚未完成前共用清單維持原值；
    /// 寫入成功的回應到達後以回傳的訂單更新目標訂單，其他訂單保留
    @Test
    func receiptToggleRequested_寫入成功_成功後更新共用訂單() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        let expected = LedgerOrder.fixture(
            id: "O1",
            status: .confirmed,
            categories: ["美妝"],
            paymentReceiptStatus: .received
        )
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let requestedOrders = LockIsolated<[SeenOrder]>([])
        let requestedStatuses = LockIsolated<[PaymentReceiptStatus]>([])
        let release = AsyncStream<Void>.makeStream()
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.updateReceiptStatus = { order, status in
                observedOrders.withValue {
                    $0.append(sharedOrders.wrappedValue)
                }
                requestedOrders.withValue {
                    $0.append(order)
                }
                requestedStatuses.withValue {
                    $0.append(status)
                }
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next()
                return [expected]
            }
        }

        // When
        await store.send(.receiptToggleRequested(id: "O1", status: .received)) {
            $0.pendingWriteCounts = ["O1": 1]
        }

        // Then
        #expect(initial.orders == [original, other])
        release.continuation.finish()
        await store.receive(\.receiptResponse) {
            $0.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0 = [expected, other]
            }
        }
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(requestedOrders.value == [SeenOrder(id: "O1", status: .confirmed)])
        #expect(requestedStatuses.value == [.received])
        #expect(initial.orders == [expected, other])
    }

    // spectra-scenario: order-write-ordering / Failed receipt status change leaves the order untouched
    /// 驗證收款切換寫入失敗時，共用清單不套用目標值，且只回報一次收款狀態寫入失敗
    @Test
    func receiptToggleRequested_寫入失敗_資料不變並回報失敗() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let requestedOrders = LockIsolated<[SeenOrder]>([])
        let requestedStatuses = LockIsolated<[PaymentReceiptStatus]>([])
        let failingUpdate: OrderService.UpdateReceiptStatus = { order, status throws(OrderError) in
            observedOrders.withValue {
                $0.append(sharedOrders.wrappedValue)
            }
            requestedOrders.withValue {
                $0.append(order)
            }
            requestedStatuses.withValue {
                $0.append(status)
            }
            throw .storage(
                .saveFailed(underlying: TestErrors.makeUnderlyingError(message: "receipt"))
            )
        }
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.updateReceiptStatus = failingUpdate
        }

        // When
        await store.send(.receiptToggleRequested(id: "O1", status: .received)) {
            $0.pendingWriteCounts = ["O1": 1]
        }

        // Then
        await store.receive(\.receiptResponse) {
            $0.pendingWriteCounts = [:]
        }
        await store.receive(\.delegate, .failed(.receipt))
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(requestedOrders.value == [SeenOrder(id: "O1", status: .confirmed)])
        #expect(requestedStatuses.value == [.received])
        #expect(initial.orders == [original, other])
    }

    /// 驗證開團詳情要求切換的訂單不在這份清單，或清單上已經是目標狀態時，依資料庫保存的訂單寫入，不會沒有反應
    ///
    /// - Parameter isListed: 訂單是否在這份清單，在的時候清單上已經是目標狀態
    @Test(arguments: [false, true])
    func receiptToggleRequested_清單沒有最新的訂單_讀出保存的訂單後寫入(isListed: Bool) async {
        // Given
        let stored = LedgerOrder.fixture(id: "O2", status: .shipping, categories: ["美妝"])
        let expected = LedgerOrder.fixture(
            id: "O2",
            status: .shipping,
            categories: ["美妝"],
            paymentReceiptStatus: .received
        )
        let initial = OrderWritesFeatureTestSupport.makeCascadeState(
            orders: isListed ? [expected, other] : [other]
        )
        let requestedOrders = LockIsolated<[SeenOrder]>([])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.fetchOrders = {
                [stored, other]
            }
            $0.orderService.updateReceiptStatus = { order, _ in
                requestedOrders.withValue {
                    $0.append(order)
                }
                return [expected]
            }
        }

        // When
        await store.send(.receiptToggleRequested(id: "O2", status: .received)) {
            $0.pendingWriteCounts = ["O2": 1]
        }

        // Then
        await store.receive(\.receiptResponse) {
            $0.pendingWriteCounts = [:]
        }
        await store.finish()
        #expect(requestedOrders.value == [SeenOrder(id: "O2", status: .shipping)])
    }

    /// 驗證保存的訂單已經是目標狀態時不再寫入
    @Test
    func receiptToggleRequested_保存的訂單已經是目標狀態_不寫入() async {
        // Given
        let stored = LedgerOrder.fixture(id: "O2", paymentReceiptStatus: .received)
        let store = TestStore(
            initialState: OrderWritesFeature.State(orders: Shared(value: [stored]))
        ) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.fetchOrders = {
                [stored]
            }
        }

        // When
        await store.send(.receiptToggleRequested(id: "O2", status: .received)) {
            $0.pendingWriteCounts = ["O2": 1]
        }

        // Then
        await store.receive(\.receiptResponse) {
            $0.pendingWriteCounts = [:]
        }
        await store.finish()
    }

    /// 驗證要求切換的訂單已經刪除時告知使用者
    @Test
    func receiptToggleRequested_訂單已經刪除_回報衝突() async {
        // Given
        let store = TestStore(
            initialState: OrderWritesFeature.State(orders: Shared(value: [other]))
        ) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.fetchOrders = {
                [other]
            }
        }

        // When
        await store.send(.receiptToggleRequested(id: "O2", status: .received)) {
            $0.pendingWriteCounts = ["O2": 1]
        }

        // Then
        await store.receive(\.receiptResponse) {
            $0.pendingWriteCounts = [:]
        }
        await store.receive(\.delegate, .failed(.conflict(isDeleted: true)))
        await store.finish()
    }
}
