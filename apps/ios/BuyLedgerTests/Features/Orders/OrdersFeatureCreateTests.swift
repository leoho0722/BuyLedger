//
//  OrdersFeatureCreateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import SwiftUI
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 `TestStore` 逐步驗證新增訂單的寫入、照片與失敗處理
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct OrdersFeatureCreateTests {

    /// 驗證新增含照片訂單存檔成功後加入清單但不自動開啟詳情
    @Test
    func presentation_新增含照片訂單存檔_不自動開啟詳情() async {
        // Given
        let photos = [Data([0xA1])]

        var draft = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        draft.draft.customerName = "新照片客戶"
        draft.draft.orderSource = "IG"
        draft.draft.categories = ["美妝"]
        draft.photos.draftPhotos = photos

        var state = OrdersFeature.State()
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.load.$hasLoaded.withLock {
            $0 = true
        }
        state.presentation.destination = .edit(draft)

        let expectedOrder = LedgerOrder.fixture(
            id: "BL-DRAFT-00000000-0000-0000-0000-000000000000",
            customer: LedgerCustomer(name: "新照片客戶", initials: "新照", tier: .new),
            status: .quoting,
            date: TestEnvironment.fixedNow,
            orderSource: "IG",
            categories: ["美妝"],
            paymentMethod: "",
            photos: photos
        )
        let createdOrders = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .incrementing
            $0.orderService.createOrder = { order in
                createdOrders.withValue {
                    $0.append(order)
                }
            }
            $0.orderService.fetchOrders = {
                [expectedOrder]
            }
        }

        // When
        await store.send(.presentation(.destination(.presented(.edit(.view(.saveTapped))))))

        // Then
        await store.receive(\.presentation.destination.presented.edit.delegate.saveRequested) {
            $0.$orders.withLock {
                $0 = [expectedOrder]
            }
        }
        await store.receive(\.presentation.delegate.saveRequested, draft)
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [expectedOrder.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.load.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.writes.delegate.saved)
        await store.receive(\.load.loadResponse)
        await store.receive(\.load.delegate.contentApplied)
        await store.finish()
        #expect(store.state.orders == [expectedOrder])
        #expect(store.state.detail.path.isEmpty)
        #expect(createdOrders.value == [expectedOrder])
    }

    /// 驗證新增訂單存檔成功後加入清單但不自動開啟詳情
    ///
    /// - Note: 新訂單一律走建立操作，誤走 `saveOrder` 會讓測試失敗
    @Test
    func presentation_新增訂單存檔_不自動開啟詳情() async {
        // Given
        var draft = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        draft.draft.customerName = "新客戶"
        draft.draft.orderSource = "IG"
        draft.draft.categories = ["美妝"]

        var state = OrdersFeature.State(orders: LedgerOrder.sampleOrders)
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.load.$hasLoaded.withLock {
            $0 = true
        }
        state.presentation.destination = .edit(draft)

        let expectedOrder = LedgerOrder.fixture(
            id: "BL-DRAFT-00000000-0000-0000-0000-000000000000",
            customer: LedgerCustomer(name: "新客戶", initials: "新客", tier: .new),
            status: .quoting,
            date: TestEnvironment.fixedNow,
            orderSource: "IG",
            categories: ["美妝"],
            paymentMethod: ""
        )
        let createdOrders = LockIsolated<[LedgerOrder]>([])

        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .incrementing
            $0.orderService.createOrder = { order in
                createdOrders.withValue {
                    $0.append(order)
                }
            }
            $0.orderService.fetchOrders = {
                [expectedOrder] + LedgerOrder.sampleOrders
            }
        }

        // When
        await store.send(.presentation(.destination(.presented(.edit(.view(.saveTapped))))))

        // Then
        await store.receive(\.presentation.destination.presented.edit.delegate.saveRequested) {
            $0.$orders.withLock {
                $0 = [expectedOrder] + LedgerOrder.sampleOrders
            }
        }
        await store.receive(\.presentation.delegate.saveRequested, draft)
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [expectedOrder.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.load.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.writes.delegate.saved)
        await store.receive(\.load.loadResponse)
        await store.receive(\.load.delegate.contentApplied)
        await store.finish()
        #expect(store.state.orders == [expectedOrder] + LedgerOrder.sampleOrders)
        #expect(store.state.detail.path.isEmpty)
        #expect(createdOrders.value == [expectedOrder])
    }

    /// 驗證新增訂單寫入失敗時，清單不加入新訂單並暫存寫入失敗提示
    @Test
    func presentation_新增操作失敗_不加入訂單() async {
        // Given
        var draft = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        draft.draft.customerName = "新客戶"
        draft.draft.orderSource = "IG"
        draft.draft.categories = ["美妝"]

        var state = OrdersFeature.State(orders: LedgerOrder.sampleOrders)
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.presentation.destination = .edit(draft)

        let expectedID = "BL-DRAFT-00000000-0000-0000-0000-000000000000"
        let failingCreate: OrderService.CreateOrder = { _ throws(OrderError) in
            throw .identifierCollision(id: expectedID)
        }

        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .incrementing
            $0.orderService.createOrder = failingCreate
        }

        // When
        await store.send(.presentation(.destination(.presented(.edit(.view(.saveTapped))))))

        // Then
        await store.receive(\.presentation.destination.presented.edit.delegate.saveRequested)
        await store.receive(\.presentation.delegate.saveRequested, draft)
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [expectedID: 1]
        }
        // 通過必填驗證後關閉表單，與寫入結果無關
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate, .failed(.save))
        let notice = OrdersPresentationFeatureTestSupport.failureNotice(
            "orders.general.message.orderSavedTry"
        )
        await store.receive(\.presentation.noticeRequested, notice) {
            $0.presentation.queue.pendingNotice = notice
        }
        #expect(store.state.orders == LedgerOrder.sampleOrders)
    }

    // spectra-scenario: shared-presentation-store / The response of a write arrives after the refresh
    /// 驗證重新讀取先顯示新增的訂單時，之後到達的新增回應不讓它出現兩筆
    @Test("重新讀取先顯示新訂單時，新增回應不讓它出現兩筆", .timeLimit(.minutes(1)))
    func saveResponse_重新讀取先顯示新訂單_清單只有一筆() async {
        // Given
        let draft = makeNewOrderDraft()
        let expectedOrder = makeExpectedNewOrder()
        let created = Signal()
        let gate = WriteGate()
        let release = Signal()
        let changes = FakeLedgerChanges()
        var state = OrdersFeature.State()
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.load.$hasLoaded.withLock {
            $0 = true
        }
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
            $0.ledgerChangeClient = changes.client
            $0.orderService.createOrder = { _ in
                created.send()
                await gate.wait()
            }
            $0.orderService.fetchOrders = {
                await release.wait()
                return [expectedOrder]
            }
        }
        await store.send(.presentation(.delegate(.saveRequested(draft))))
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [expectedOrder.id: 1]
        }
        await created.wait()

        // When
        changes.advance()
        await store.send(.rootRequest(.refresh(sequence: 1)))
        await store.receive(\.load.refreshRequested) {
            $0.load.refreshGate.beginRead(sequence: 1)
        }
        release.send()
        await store.receive(\.load.loadResponse) {
            $0.$orders.withLock {
                $0 = [expectedOrder]
            }
        }
        await store.receive(\.load.delegate.contentApplied)
        gate.open()

        // Then
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.saved)
        await store.receive(\.load.loadResponse)
        await store.receive(\.load.delegate.contentApplied)
        await store.finish()
        #expect(store.state.orders == [expectedOrder])
    }

    // spectra-scenario: shared-presentation-store / A change during the first load
    /// 驗證第一次載入途中收到新增訂單的回應時，載入照常完成，之後再重新載入一次
    @Test("第一次載入途中收到新增回應時，載入完成後再讀一次", .timeLimit(.minutes(1)))
    func saveResponse_第一次載入途中收到_載入完成後重新載入一次() async {
        // Given
        let draft = makeNewOrderDraft()
        let expectedOrder = makeExpectedNewOrder()
        let gate = WriteGate()
        let firstRelease = Signal()
        let secondRelease = Signal()
        let reads = LockIsolated(0)
        let changes = FakeLedgerChanges()
        var state = OrdersFeature.State()
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
            $0.ledgerChangeClient = changes.client
            $0.orderService.createOrder = { _ in
                await gate.wait()
                changes.advance()
            }
            $0.orderService.fetchOrders = {
                let read = reads.withValue {
                    $0 += 1
                    return $0
                }
                guard read == 1 else {
                    await secondRelease.wait()
                    return [expectedOrder]
                }
                await firstRelease.wait()
                return []
            }
        }
        await store.send(.rootRequest(.load)) {
            $0.load.$isLoading.withLock {
                $0 = true
            }
        }
        await store.receive(\.load.loadRequested) {
            $0.load.refreshGate.beginRead(sequence: 0)
        }
        await store.send(.presentation(.delegate(.saveRequested(draft))))
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [expectedOrder.id: 1]
        }

        // When
        gate.open()
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
            $0.$orders.withLock {
                $0 = [expectedOrder]
            }
            _ = $0.load.refreshGate.restartRefresh(
                sequence: 1,
                hasLoaded: false,
                isLoading: true
            )
        }
        await store.receive(\.writes.delegate.saved)
        firstRelease.send()

        // Then
        await store.receive(\.load.loadResponse) {
            $0.load.$isLoading.withLock {
                $0 = false
            }
            $0.load.$hasLoaded.withLock {
                $0 = true
            }
            $0.$orders.withLock {
                $0 = []
            }
            $0.load.refreshGate.beginRead(sequence: 1)
        }
        await store.receive(\.load.delegate.contentApplied)
        secondRelease.send()
        await store.receive(\.load.loadResponse) {
            $0.$orders.withLock {
                $0 = [expectedOrder]
            }
        }
        await store.receive(\.load.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 2)
    }
}

// MARK: - Private Method

private extension OrdersFeatureCreateTests {

    /// 建立新增訂單的表單
    ///
    /// - Returns: 填好客戶、來源與類別的新增表單
    func makeNewOrderDraft() -> OrderEditFeature.State {
        var draft = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        draft.draft.customerName = "新客戶"
        draft.draft.orderSource = "IG"
        draft.draft.categories = ["美妝"]
        return draft
    }

    /// 建立新增表單預期寫出的訂單
    ///
    /// - Returns: 以固定識別值編號的新訂單
    func makeExpectedNewOrder() -> LedgerOrder {
        LedgerOrder.fixture(
            id: "BL-DRAFT-00000000-0000-0000-0000-000000000000",
            customer: LedgerCustomer(name: "新客戶", initials: "新客", tier: .new),
            status: .quoting,
            date: TestEnvironment.fixedNow,
            orderSource: "IG",
            categories: ["美妝"],
            paymentMethod: ""
        )
    }
}
