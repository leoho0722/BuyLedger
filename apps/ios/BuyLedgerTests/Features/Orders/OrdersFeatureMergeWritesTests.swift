//
//  OrdersFeatureMergeWritesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import Clocks
import ComposableArchitecture
import SwiftUI
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 TestStore 逐步驗證合併寫入失敗後的來源資料與通知
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct OrdersFeatureMergeWritesTests {

    // spectra-scenario: order-merge / Persistence failure leaves no partial merge
    // spectra-scenario: order-write-ordering / Merge is a deliberate exception to write-then-update ordering
    /// 驗證編輯表單儲存合併寫入失敗時，訂單列表還原成合併前的 A、B 兩筆，失敗提示暫存在 `pendingNotice`
    @Test
    func presentation_編輯表單儲存合併寫入失敗_還原來源並暫存失敗通知() async {
        // Given
        let original = LedgerOrder.fixture(id: "A", categories: ["美妝"])
        let other = LedgerOrder.fixture(id: "B", status: .shipping, categories: ["食品"])
        var draft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        draft.customerName = "測試客戶"
        draft.orderSource = "IG"
        draft.categories = ["美妝", "食品"]
        let edit = OrderEditFeature.State(
            id: UUID(2),
            currentDate: TestEnvironment.fixedNow,
            prefill: OrderEditFeature.State.Prefill(
                draft: draft,
                mergeSources: [original, other],
                keptPhotos: []
            )
        )
        let expected = LedgerOrder.fixture(
            id: "BL-DRAFT-00000000-0000-0000-0000-000000000000",
            status: .quoting,
            date: TestEnvironment.fixedNow,
            orderSource: "IG",
            categories: ["美妝", "食品"],
            paymentMethod: "",
            mergedSourceIDs: ["A", "B"]
        )
        let sourceA = LedgerOrder.fixture(id: "A", status: .merged, categories: ["美妝"])
        let sourceB = LedgerOrder.fixture(id: "B", status: .merged, categories: ["食品"])
        let notice = OrdersPresentationFeatureTestSupport.failureNotice(
            "orders.general.message.mergedOrderSaved"
        )
        let clock = TestClock()
        let failingMerge: OrderService.MergeOrders = { _, _ throws(OrderError) in
            do {
                try await clock.sleep(for: .seconds(1))
            } catch {
                throw .storage(.saveFailed(underlying: error))
            }
            throw .storage(.saveFailed(underlying: TestErrors.makeUnderlyingError(message: "失敗")))
        }
        var initial = OrdersFeature.State()
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.$orders.withLock { $0 = [original, other] }
        initial.presentation.destination = .edit(edit)
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
            $0.orderService.mergeOrders = failingMerge
        }

        // When
        await store.send(.presentation(.destination(.presented(.edit(.view(.saveTapped))))))

        // Then
        await store.receive(\.presentation.destination.presented.edit.delegate.saveRequested) {
            $0.$orders.withLock {
                $0 = [expected, sourceA, sourceB]
            }
        }
        await store.receive(\.presentation.delegate.saveRequested)
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [expected.id: 1, "A": 1, "B": 1]
            $0.writes.pendingMergeCount = 1
            $0.load.refreshGate.isHoldingRefreshes = true
        }
        await store.receive(\.writes.delegate, .merged(id: expected.id))
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await clock.advance(by: .seconds(1))
        await store.receive(\.writes.mergeResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0 = [original, other]
            }
            $0.writes.pendingMergeCount = 0
            $0.load.refreshGate.isHoldingRefreshes = false
        }
        await store.receive(\.writes.delegate, .failed(.merge))
        await store.receive(\.presentation.noticeRequested, notice) {
            $0.presentation.queue.pendingNotice = notice
        }
        #expect(store.state.orders == [original, other])
        #expect(store.state.detail.path.isEmpty)
        await store.finish()
    }

    // spectra-scenario: order-write-ordering / Another order changes while a merge is being saved
    /// 驗證合併等待寫入時另一筆訂單改了狀態，合併失敗後來源還原成合併前的內容，另一筆保留它的改變
    @Test
    func saveRequested_合併等待寫入時另一筆訂單改變_失敗後保留它的改變() async {
        // Given
        let primary = LedgerOrder.fixture(id: "A0001", chargedAmount: 1_200)
        let secondary = LedgerOrder.fixture(id: "A0002", chargedAmount: 300)
        let other = LedgerOrder.fixture(id: "A0003", status: .confirmed)
        let changedOther = LedgerOrder.fixture(id: "A0003", status: .arrived)
        let orders = [primary, secondary, other]
        let notice = OrdersPresentationFeatureTestSupport.failureNotice(
            "orders.general.message.mergedOrderSaved"
        )
        let mergeGate = WriteGate()
        let statusGate = WriteGate()
        let failingMerge: OrderService.MergeOrders = { _, _ throws(OrderError) in
            await mergeGate.wait()
            throw .storage(.saveFailed(underlying: TestErrors.makeUnderlyingError(message: "失敗")))
        }
        let merged = primary.merged(with: secondary, now: TestEnvironment.fixedNow) { _ in false }
        let edit = OrderEditFeature.State(
            id: UUID(2),
            currentDate: TestEnvironment.fixedNow,
            prefill: OrderEditFeature.State.Prefill(
                draft: OrderDraft(original: merged, currentDate: TestEnvironment.fixedNow),
                mergeSources: [primary, secondary],
                keptPhotos: []
            )
        )
        let plan = OrderMergeSavePlan(edit: edit, orders: orders) { UUID(0).uuidString }
        var initial = OrdersFeatureTestSupport.makeState(orders: orders)
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
            $0.orderService.mergeOrders = failingMerge
            $0.orderService.updateStatus = { _, _ in
                await statusGate.wait()
                return [changedOther]
            }
        }
        await store.send(.presentation(.delegate(.saveRequested(edit)))) {
            $0.$orders.withLock { $0 = plan.updatedOrders }
        }
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [plan.order.id: 1, "A0001": 1, "A0002": 1]
            $0.writes.pendingMergeCount = 1
            $0.load.refreshGate.isHoldingRefreshes = true
        }
        await store.receive(\.writes.delegate, .merged(id: plan.order.id))

        // When
        await store.send(.list(.delegate(.requested(.changeStatus(id: "A0003", status: .arrived)))))
        await store.receive(\.writes.statusChangeRequested) {
            $0.writes.pendingWriteCounts["A0003"] = 1
        }
        statusGate.open()
        await store.receive(\.writes.statusResponse) {
            $0.writes.pendingWriteCounts["A0003"] = nil
            $0.$orders.withLock { orders in
                orders = orders.map { $0.id == "A0003" ? changedOther : $0 }
            }
        }
        mergeGate.open()

        // Then
        await store.receive(\.writes.mergeResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock { $0 = [primary, secondary, changedOther] }
            $0.writes.pendingMergeCount = 0
            $0.load.refreshGate.isHoldingRefreshes = false
        }
        await store.receive(\.writes.delegate, .failed(.merge))
        await store.receive(\.presentation.noticeRequested, notice) {
            $0.presentation.notice = notice
        }
        await store.finish()
    }

    /// 驗證合併失敗的提示已暫存、表單關好時，提示設進獨立的 `notice`，`pendingNotice` 清空
    @Test
    func formSheetDismissed_合併失敗通知已暫存_關好表單後呈現失敗提示() async {
        // Given
        let original = LedgerOrder.fixture(id: "A", categories: ["美妝"])
        let other = LedgerOrder.fixture(id: "B", status: .shipping, categories: ["食品"])
        let notice = OrdersPresentationFeatureTestSupport.failureNotice(
            "orders.general.message.mergedOrderSaved"
        )
        var initial = OrdersFeature.State()
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.$orders.withLock {
            $0 = [original, other]
        }
        initial.presentation.queue.isFormClosing = true
        initial.presentation.queue.pendingNotice = notice
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.view(.formSheetDismissed)) {
            $0.presentation.queue.isFormClosing = false
            $0.presentation.queue.pendingNotice = nil
            $0.presentation.notice = notice
        }

        // Then
        #expect(store.state.orders == [original, other])
        #expect(store.state.presentation.notice == notice)
        await store.finish()
    }
}
