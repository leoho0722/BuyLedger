//
//  OrdersLoadFeatureRequestsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersLoadFeature` 的單元測試，以 TestStore 逐步驗證載入請求的重複略過、失敗後的重新讀取與錯誤回報
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct OrdersLoadFeatureRequestsTests {

    /// 驗證第一次讀取尚未完成時再送出載入請求，會被略過只讀取一次，讀取完成後才回寫訂單與載入旗標
    @Test
    func loadRequested_第一次讀取暫停時重複請求_只讀取一次() async {
        // Given
        let order = LedgerOrder.fixture(id: "O1")
        let reads = LockIsolated(0)
        let started = AsyncStream<Void>.makeStream()
        let release = AsyncStream<Void>.makeStream()
        let store = TestStore(initialState: OrdersLoadFeatureTestSupport.makeState()) {
            OrdersLoadFeature()
        } withDependencies: {
            $0.orderService.fetchOrders = {
                reads.withValue {
                    $0 += 1
                }
                started.continuation.yield(())
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next()
                return [order]
            }
        }
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.refreshGate.beginRead(sequence: 0)
        }

        // When
        await store.send(.loadRequested)

        // Then
        var iterator = started.stream.makeAsyncIterator()
        _ = await iterator.next()
        #expect(reads.value == 1)
        #expect(store.state.isLoading)
        release.continuation.finish()
        started.continuation.finish()
        await store.receive(\.loadResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$orders.withLock {
                $0 = [order]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 1)
    }

    /// 驗證讀取失敗時，顯示載入失敗原因並送出 `delegate.loadFailed` 通知
    @Test
    func loadRequested_讀取失敗_回報錯誤並委派父層() async {
        // Given
        let fetch: OrderService.FetchOrders = { () throws(PersistenceError) in
            throw .fetchFailed(underlying: TestErrors.makeUnderlyingError(message: "read"))
        }
        let store = TestStore(initialState: OrdersLoadFeatureTestSupport.makeState()) {
            OrdersLoadFeature()
        } withDependencies: {
            $0.orderService.fetchOrders = fetch
        }

        // When
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.refreshGate.beginRead(sequence: 0)
        }

        // Then
        await store.receive(\.loadResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            $0.$errorMessage.withLock {
                $0 = "orders.general.message.ordersLoadedTry"
            }
        }
        await store.receive(\.delegate.loadFailed)
        await store.finish()
    }

    // spectra-scenario: campaign-analytics-surfaces / Opening the orders tab after a failed first load requests the orders again
    /// 驗證失敗後再次請求時，先清除 `errorMessage` 並重新讀取，讀取成功後回寫訂單，`errorMessage` 維持 `nil`
    @Test
    func loadRequested_失敗後再次請求_清除錯誤並重新讀取() async {
        // Given
        let order = LedgerOrder.fixture(id: "O1")
        let reads = LockIsolated(0)
        let initial = OrdersLoadFeatureTestSupport.makeState()
        initial.$errorMessage.withLock {
            $0 = "orders.general.message.ordersLoadedTry"
        }
        let fetch: OrderService.FetchOrders = {
            reads.withValue {
                $0 += 1
            }
            return [order]
        }
        let store = TestStore(initialState: initial) {
            OrdersLoadFeature()
        } withDependencies: {
            $0.orderService.fetchOrders = fetch
        }

        // When
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.$errorMessage.withLock {
                $0 = nil
            }
            $0.refreshGate.beginRead(sequence: 0)
        }

        // Then
        await store.receive(\.loadResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$orders.withLock {
                $0 = [order]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 1)
        #expect(store.state.errorMessage == nil)
    }

    /// 驗證已成功載入時送出載入請求，直接略過，不呼叫 `fetchOrders`
    @Test
    func loadRequested_已載入_略過讀取() async {
        // Given
        let initial = OrdersLoadFeatureTestSupport.makeState()
        initial.$hasLoaded.withLock {
            $0 = true
        }
        let store = TestStore(initialState: initial) {
            OrdersLoadFeature()
        }

        // When
        await store.send(.loadRequested)

        // Then
        await store.finish()
        #expect(store.state.hasLoaded)
        #expect(store.state.isLoading == false)
    }

    // spectra-scenario: shared-presentation-store / A change during the first load
    /// 驗證第一次讀取途中收到變更時，先顯示這次結果或失敗，再重新讀取一次並清除錯誤
    ///
    /// - Parameter isFirstReadFailing: 第一次讀取是否失敗
    @Test("第一次讀取訂單途中收到變更時，讀完後再讀一次", .timeLimit(.minutes(1)), arguments: [false, true])
    func refreshRequested_第一次讀取途中收到變更_讀完後再讀一次(isFirstReadFailing: Bool) async {
        // Given
        let order = LedgerOrder.fixture(id: "O1")
        let reads = LockIsolated(0)
        let firstRelease = Signal()
        let secondRelease = Signal()
        let changes = FakeLedgerChanges()
        let fetch: OrderService.FetchOrders = { () throws(PersistenceError) in
            let read = reads.withValue {
                $0 += 1
                return $0
            }
            guard read == 1 else {
                await secondRelease.wait()
                return [order]
            }
            await firstRelease.wait()
            guard !isFirstReadFailing else {
                throw .fetchFailed(underlying: TestErrors.makeUnderlyingError(message: "read"))
            }
            return []
        }
        let store = TestStore(initialState: OrdersLoadFeatureTestSupport.makeState()) {
            OrdersLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.orderService.fetchOrders = fetch
        }
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.refreshGate.beginRead(sequence: 0)
        }

        // When
        changes.advance()
        await store.send(.refreshRequested(sequence: 1)) {
            _ = $0.refreshGate.requestRefresh(
                sequence: 1,
                currentSequence: 1,
                hasLoaded: false,
                isLoading: true
            )
        }
        firstRelease.send()

        // Then
        await store.receive(\.loadResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            if isFirstReadFailing {
                $0.$errorMessage.withLock {
                    $0 = "orders.general.message.ordersLoadedTry"
                }
            } else {
                $0.$hasLoaded.withLock {
                    $0 = true
                }
            }
            $0.refreshGate.beginRead(sequence: 1)
        }
        if isFirstReadFailing {
            await store.receive(\.delegate.loadFailed)
        } else {
            await store.receive(\.delegate.contentApplied)
        }
        secondRelease.send()
        await store.receive(\.loadResponse) {
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$errorMessage.withLock {
                $0 = nil
            }
            $0.$orders.withLock {
                $0 = [order]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 2)
    }

    // spectra-scenario: shared-presentation-store / Two changes in quick succession
    /// 驗證重新讀取途中又收到變更時取消前一次讀取，只套用第二次的結果
    @Test("重讀途中又收到變更時，只套用第二次讀到的內容", .timeLimit(.minutes(1)))
    func refreshRequested_重新讀取途中又收到變更_只套用第二次結果() async {
        // Given
        let stale = LedgerOrder.fixture(id: "O1")
        let latest = LedgerOrder.fixture(id: "O2")
        let reads = LockIsolated(0)
        let firstStarted = Signal()
        let firstCancelled = Signal()
        let secondRelease = Signal()
        let changes = FakeLedgerChanges()
        let initial = OrdersLoadFeatureTestSupport.makeState()
        initial.$hasLoaded.withLock {
            $0 = true
        }
        let store = TestStore(initialState: initial) {
            OrdersLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.orderService.fetchOrders = {
                let read = reads.withValue {
                    $0 += 1
                    return $0
                }
                guard read == 1 else {
                    await secondRelease.wait()
                    return [latest]
                }
                firstStarted.send()
                try? await firstCancelled.sleepUntilCancelled() // 只等取消，取消錯誤不用處理
                return [stale]
            }
        }
        changes.advance()
        await store.send(.refreshRequested(sequence: 1)) {
            $0.refreshGate.beginRead(sequence: 1)
        }
        await firstStarted.wait()

        // When
        changes.advance()
        await store.send(.refreshRequested(sequence: 2)) {
            $0.refreshGate.beginRead(sequence: 2)
        }

        // Then
        await firstCancelled.wait()
        secondRelease.send()
        await store.receive(\.loadResponse) {
            $0.$orders.withLock {
                $0 = [latest]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 2)
    }

    /// 驗證重新讀取失敗時保留目前的訂單、不顯示錯誤，下一次變更再讀
    @Test("重讀失敗時保留原有內容，下次變更再讀", .timeLimit(.minutes(1)))
    func refreshRequested_重新讀取失敗_保留內容並在下次變更再讀() async {
        // Given
        let shown = LedgerOrder.fixture(id: "O1")
        let latest = LedgerOrder.fixture(id: "O2")
        let reads = LockIsolated(0)
        let secondRelease = Signal()
        let changes = FakeLedgerChanges()
        let initial = OrdersLoadFeatureTestSupport.makeState(orders: [shown])
        initial.$hasLoaded.withLock {
            $0 = true
        }
        let fetch: OrderService.FetchOrders = { () throws(PersistenceError) in
            let read = reads.withValue {
                $0 += 1
                return $0
            }
            guard read > 1 else {
                throw .fetchFailed(underlying: TestErrors.makeUnderlyingError(message: "read"))
            }
            await secondRelease.wait()
            return [latest]
        }
        let store = TestStore(initialState: initial) {
            OrdersLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.orderService.fetchOrders = fetch
        }
        changes.advance()
        await store.send(.refreshRequested(sequence: 1)) {
            $0.refreshGate.beginRead(sequence: 1)
        }
        await store.receive(\.loadResponse) {
            _ = $0.refreshGate.finishRead(
                sequence: 1,
                currentSequence: 1,
                isFirstLoad: false,
                isSuccess: false
            )
        }
        #expect(store.state.orders == [shown])
        #expect(store.state.errorMessage == nil)

        // When
        changes.advance()
        await store.send(.refreshRequested(sequence: 2)) {
            $0.refreshGate.beginRead(sequence: 2)
        }
        secondRelease.send()

        // Then
        await store.receive(\.loadResponse) {
            $0.$orders.withLock {
                $0 = [latest]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 2)
    }
}
