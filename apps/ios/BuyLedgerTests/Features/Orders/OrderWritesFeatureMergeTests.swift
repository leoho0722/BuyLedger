//
//  OrderWritesFeatureMergeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import Clocks
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderWritesFeature` 的單元測試，以 `TestStore` 驗證先更新合併清單、再寫入一次，失敗時還原訂單
@MainActor
@Suite(.dependencies(TestEnvironment.fixDateEnvironment))
struct OrderWritesFeatureMergeTests {

    // MARK: - Properties

    /// 合併請求中的預期新增結果，以字面值獨立定義
    private let expectedMergedOrder = LedgerOrder.fixture(
        id: "BL-DRAFT-00000000-0000-0000-0000-000000000000",
        customer: LedgerCustomer(name: "合併客戶", initials: "TC", tier: .regular),
        status: .quoting,
        date: TestEnvironment.fixedNow,
        orderSource: "IG",
        categories: ["美妝", "食品"],
        paymentMethod: "",
        photos: [Data([8])],
        mergedSourceIDs: ["O1", "OTHER"]
    )

    /// 包含兩筆來源與一張保留照片的合併草稿表單
    private let mergeEdit: OrderEditFeature.State = {
        var draft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        draft.customerName = "合併客戶"
        draft.orderSource = "IG"
        draft.categories = ["美妝", "食品"]
        return OrderEditFeature.State(
            id: UUID(2),
            currentDate: TestEnvironment.fixedNow,
            prefill: OrderEditFeature.State.Prefill(
                draft: draft,
                mergeSources: [
                    OrderWritesFeatureTestSupport.original(),
                    OrderWritesFeatureTestSupport.other(),
                ],
                keptPhotos: [Data([8])]
            )
        )
    }()

    // spectra-scenario: order-merge / Save commits the merge
    /// 驗證合併成功時，寫入前已把兩筆來源改為已合併並加入結果，寫入服務收到合併結果與草稿所依據的來源訂單，
    /// 成功回應不再改動清單
    @Test
    func saveRequested_合併成功_先更新訂單再單次落盤() async {
        // Given
        let initial = OrderWritesFeatureTestSupport.makeState()
        let expected = expectedMergedOrder
        let sourceA = LedgerOrder.fixture(id: "O1", status: .merged, categories: ["美妝"])
        let sourceB = LedgerOrder.fixture(id: "OTHER", status: .merged, categories: ["食品"])
        let shared = initial.$orders
        let observed = LockIsolated<[[LedgerOrder]]>([])
        let saved = LockIsolated<[LedgerOrder]>([])
        let consumed = LockIsolated<[[LedgerOrder]]>([])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
            $0.orderService.mergeOrders = { order, sources in
                observed.withValue {
                    $0.append(shared.wrappedValue)
                }
                saved.withValue {
                    $0.append(order)
                }
                consumed.withValue {
                    $0.append(sources)
                }
            }
        }

        // When
        await store.send(.saveRequested(mergeEdit)) {
            $0.pendingWriteCounts = [expected.id: 1, "O1": 1, "OTHER": 1]
            $0.$orders.withLock {
                $0 = [expected, sourceA, sourceB]
            }
            $0.pendingMergeCount = 1
        }

        // Then
        await store.receive(\.delegate, .merged(id: expected.id))
        await store.receive(\.mergeResponse) {
            $0.pendingWriteCounts = [:]
            $0.pendingMergeCount = 0
        }
        #expect(observed.value == [[expected, sourceA, sourceB]])
        #expect(saved.value == [expected])
        #expect(
            consumed.value == [[
                OrderWritesFeatureTestSupport.original(),
                OrderWritesFeatureTestSupport.other(),
            ]]
        )
        #expect(store.state.orders == [expected, sourceA, sourceB])
        await store.finish()
    }

    // spectra-scenario: order-merge / Persistence failure leaves no partial merge
    // spectra-scenario: order-write-ordering / Merge is a deliberate exception to write-then-update ordering
    /// 驗證合併失敗時，寫入前先更新合併清單，失敗回應到達後還原訂單並回報合併失敗
    @Test
    func saveRequested_合併失敗_回滾快照並回報失敗() async {
        // Given
        let original = OrderWritesFeatureTestSupport.original()
        let other = OrderWritesFeatureTestSupport.other()
        let initial = OrderWritesFeatureTestSupport.makeState()
        let expected = expectedMergedOrder
        let sourceA = LedgerOrder.fixture(id: "O1", status: .merged, categories: ["美妝"])
        let sourceB = LedgerOrder.fixture(id: "OTHER", status: .merged, categories: ["食品"])
        let clock = TestClock()
        let shared = initial.$orders
        let observed = LockIsolated<[[LedgerOrder]]>([])
        let failingMerge: OrderService.MergeOrders = { _, _ throws(OrderError) in
            observed.withValue {
                $0.append(shared.wrappedValue)
            }
            do {
                try await clock.sleep(for: .seconds(1))
            } catch {
                throw .storage(.saveFailed(underlying: error))
            }
            throw .storage(.saveFailed(underlying: TestErrors.makeUnderlyingError(message: "失敗")))
        }
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
            $0.orderService.mergeOrders = failingMerge
        }

        // When
        await store.send(.saveRequested(mergeEdit)) {
            $0.pendingWriteCounts = [expected.id: 1, "O1": 1, "OTHER": 1]
            $0.$orders.withLock {
                $0 = [expected, sourceA, sourceB]
            }
            $0.pendingMergeCount = 1
        }

        // Then
        await store.receive(\.delegate, .merged(id: expected.id))
        #expect(store.state.orders == [expected, sourceA, sourceB])
        await clock.advance(by: .seconds(1))
        await store.receive(\.mergeResponse) {
            $0.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0 = [original, other]
            }
            $0.pendingMergeCount = 0
        }
        await store.receive(\.delegate, .failed(.merge))
        #expect(observed.value == [[expected, sourceA, sourceB]])
        #expect(store.state.orders == [original, other])
        await store.finish()
    }

    // spectra-scenario: order-write-ordering / Another order changes while a merge is being saved
    /// 驗證合併等待回應期間另一筆訂單改變時，失敗後只回復這次合併動到的訂單
    @Test("合併失敗只回復來源訂單，保留等待期間的其他修改")
    func saveRequested_合併等待期間另一筆改變_失敗只回復來源訂單() async {
        // Given
        let original = OrderWritesFeatureTestSupport.original()
        let other = OrderWritesFeatureTestSupport.other()
        let third = LedgerOrder.fixture(id: "O3", categories: ["服飾"], campaignNames: ["舊團"])
        let changedThird = LedgerOrder.fixture(
            id: "O3",
            categories: ["服飾"],
            campaignNames: ["新團"]
        )
        let initial = OrderWritesFeatureTestSupport.makeCascadeState(
            orders: [original, other, third]
        )
        let expected = expectedMergedOrder
        let sourceA = LedgerOrder.fixture(id: "O1", status: .merged, categories: ["美妝"])
        let sourceB = LedgerOrder.fixture(id: "OTHER", status: .merged, categories: ["食品"])
        let gate = WriteGate()
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
            $0.orderService.mergeOrders = { _, _ throws(OrderError) in
                await gate.wait()
                throw .storage(
                    .saveFailed(underlying: TestErrors.makeUnderlyingError(message: "失敗"))
                )
            }
        }
        await store.send(.saveRequested(mergeEdit)) {
            $0.pendingWriteCounts = [expected.id: 1, "O1": 1, "OTHER": 1]
            $0.$orders.withLock {
                $0 = [expected, sourceA, sourceB, third]
            }
            $0.pendingMergeCount = 1
        }
        await store.receive(\.delegate, .merged(id: expected.id))

        // When
        await store.send(.cascadeRequested(.campaignRenamed(from: "舊團", to: "新團"))) {
            $0.$orders.withLock {
                $0 = [expected, sourceA, sourceB, changedThird]
            }
        }
        gate.open()

        // Then
        await store.receive(\.mergeResponse) {
            $0.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0 = [original, other, changedThird]
            }
            $0.pendingMergeCount = 0
        }
        await store.receive(\.delegate, .failed(.merge))
        await store.finish()
    }
}
