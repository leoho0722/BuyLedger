//
//  OrderWritesFeatureCreateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderWritesFeature` 的單元測試，以 `TestStore` 逐步驗證編輯既有訂單一律以更新寫入、
/// 新建訂單寫入後插入，以及新建撞號時的失敗回報
@MainActor
@Suite(.dependencies(TestEnvironment.fixDateEnvironment))
struct OrderWritesFeatureCreateTests {

    // MARK: - Properties

    /// 失敗情境下應維持不變的原訂單
    private let original = OrderWritesFeatureTestSupport.original()

    /// 不參與操作的另一筆訂單
    private let other = OrderWritesFeatureTestSupport.other()

    /// 驗證開啟表單時的訂單不論是否仍在共用清單內，儲存都以開啟時的內容當基底呼叫 `saveOrder`，不建立新訂單；
    /// 已不在清單內時，成功回應不把它插回清單
    ///
    /// - Parameter isOriginalPresent: 原訂單是否仍在共用清單內
    /// - Note: 未覆寫的 `createOrder` 與 `uuid` 被呼叫時測試會失敗
    @Test(arguments: [true, false])
    func saveRequested_原訂單存在或已移除_一律以原訂單為基底更新(isOriginalPresent: Bool) async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        if !isOriginalPresent {
            initial.$orders.withLock {
                $0 = [other]
            }
        }
        let edit = OrderWritesFeatureTestSupport.makeEdit()
        let expected = LedgerOrder.fixture(
            id: "O1",
            customer: LedgerCustomer(name: "測試客戶", initials: "TC", tier: .regular),
            status: .confirmed,
            categories: ["美妝"],
            notes: "已修改"
        )
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let calls = LockIsolated<[LedgerOrder]>([])
        let bases = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.orderService.saveOrder = { order, base in
                observedOrders.withValue {
                    $0.append(sharedOrders.wrappedValue)
                }
                calls.withValue {
                    $0.append(order)
                }
                bases.withValue {
                    $0.append(base)
                }
            }
        }

        // When
        await store.send(.saveRequested(edit)) {
            $0.pendingWriteCounts = ["O1": 1]
        }

        // Then
        await store.receive(\.saveResponse) {
            $0.pendingWriteCounts = [:]
            if isOriginalPresent {
                $0.$orders.withLock {
                    $0 = [expected, other]
                }
            }
        }
        await store.receive(\.delegate, .saved(id: "O1", isNewOrder: false))
        await store.finish()
        let expectedBeforeWrite = isOriginalPresent ? [original, other] : [other]
        #expect(observedOrders.value == [expectedBeforeWrite])
        #expect(calls.value == [expected])
        #expect(bases.value == [original])
        #expect(initial.orders == (isOriginalPresent ? [expected, other] : [other]))
    }

    /// 驗證新建訂單帶有照片時，`createOrder` 收到的訂單含該照片，寫入成功的回應後才把新訂單插入共用清單最前方
    @Test
    func saveRequested_新建含照片成功_建立後插入訂單() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        var edit = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        edit.draft.customerName = "新客戶"
        edit.draft.orderSource = "IG"
        edit.draft.categories = ["美妝"]
        edit.photos.draftPhotos = [Data([3, 4])]
        let expected = LedgerOrder.fixture(
            id: "BL-DRAFT-00000000-0000-0000-0000-000000000001",
            customer: LedgerCustomer(name: "新客戶", initials: "新客", tier: .new),
            status: .quoting,
            date: TestEnvironment.fixedNow,
            orderSource: "IG",
            categories: ["美妝"],
            paymentMethod: "",
            photos: [Data([3, 4])]
        )
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let calls = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(1))
            $0.orderService.createOrder = { order in
                observedOrders.withValue {
                    $0.append(sharedOrders.wrappedValue)
                }
                calls.withValue {
                    $0.append(order)
                }
            }
        }

        // When
        await store.send(.saveRequested(edit)) {
            $0.pendingWriteCounts = [expected.id: 1]
        }

        // Then
        await store.receive(\.saveResponse) {
            $0.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0.insert(expected, at: 0)
            }
        }
        await store.receive(\.delegate, .saved(id: expected.id, isNewOrder: true))
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(calls.value == [expected])
    }

    /// 驗證新建訂單撞號時只呼叫 `createOrder` 而不改走 `saveOrder`，共用清單不加入該訂單，並回報儲存失敗
    @Test
    func saveRequested_新建撞號_不加入訂單並回報失敗() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        let sharedOrders = initial.$orders
        let observedOrders = LockIsolated<[[LedgerOrder]]>([])
        let calls = LockIsolated<[LedgerOrder]>([])
        let failingCreate: OrderService.CreateOrder = { order throws(OrderError) in
            observedOrders.withValue {
                $0.append(sharedOrders.wrappedValue)
            }
            calls.withValue {
                $0.append(order)
            }
            throw .identifierCollision(id: order.id)
        }
        let edit = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(1))
            $0.orderService.createOrder = failingCreate
        }

        // When
        await store.send(.saveRequested(edit)) {
            $0.pendingWriteCounts = ["BL-DRAFT-00000000-0000-0000-0000-000000000001": 1]
        }

        // Then
        await store.receive(\.saveResponse) {
            $0.pendingWriteCounts = [:]
        }
        await store.receive(\.delegate, .failed(.save))
        await store.finish()
        #expect(observedOrders.value == [[original, other]])
        #expect(calls.value.count == 1)
        #expect(calls.value.first?.id == "BL-DRAFT-00000000-0000-0000-0000-000000000001")
        #expect(initial.orders == [original, other])
    }
}
