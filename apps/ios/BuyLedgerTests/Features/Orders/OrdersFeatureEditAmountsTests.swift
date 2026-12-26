//
//  OrdersFeatureEditAmountsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 TestStore 逐步驗證訂單編輯的金額、費用清單與成本欄位寫入
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct OrdersFeatureEditAmountsTests {

    /// 驗證修改訂單狀態、幣別與實收金額後儲存，三個欄位都寫回清單
    @Test
    func presentation_更新狀態幣別與金額_儲存後反映訂單() async {
        // Given
        let original = LedgerOrder.fixture(id: "order-1", categories: ["美妝"])

        var draft = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        draft.draft.status = .delivered
        draft.draft.currency = .jpy
        draft.draft.chargedAmount = 9_876

        var state = OrdersFeature.State(orders: [original])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.presentation.destination = .edit(draft)

        let savedOrders = LockIsolated<[LedgerOrder]>([])
        let savedBases = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrder = { order, base in
                savedOrders.withValue {
                    $0.append(order)
                }
                savedBases.withValue {
                    $0.append(base)
                }
            }
        }
        let expectedOrder = LedgerOrder.fixture(
            id: "order-1",
            status: .delivered,
            currency: .jpy,
            chargedAmount: 9_876,
            categories: ["美妝"]
        )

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
            $0.writes.pendingWriteCounts = [original.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.saved)
        #expect(savedOrders.value == [expectedOrder])
        #expect(savedBases.value == [original])
    }

    /// 驗證修改成本明細與費用清單後儲存，各欄位照輸入值寫回清單
    @Test
    func presentation_更新成本明細欄位_儲存後反映訂單() async {
        // Given
        let original = LedgerOrder.fixture(id: "order-1", categories: ["美妝"])
        let feeEntries = [
            OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.025")),
            OrderFeeEntry.fixture(
                name: "平台手續費",
                value: Decimal.literal("0.04"),
                origin: .orderSource
            ),
        ]

        var draft = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        draft.draft.itemCost = 5_000
        draft.draft.domesticShipping = 100
        draft.draft.internationalShipping = 250
        draft.draft.feeEntries = feeEntries

        var state = OrdersFeature.State(orders: [original])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.presentation.destination = .edit(draft)

        let savedOrders = LockIsolated<[LedgerOrder]>([])
        let savedBases = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrder = { order, base in
                savedOrders.withValue {
                    $0.append(order)
                }
                savedBases.withValue {
                    $0.append(base)
                }
            }
        }
        let expectedOrder = LedgerOrder.fixture(
            id: "order-1",
            itemCost: 5_000,
            domesticShipping: 100,
            internationalShipping: 250,
            categories: ["美妝"],
            feeEntries: feeEntries
        )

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
            $0.writes.pendingWriteCounts = [original.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.saved)
        #expect(savedOrders.value == [expectedOrder])
        #expect(savedBases.value == [original])
    }

    /// 驗證比例費用輸入小於 0 或大於 1 時，儲存前分別調成 0 與 1，固定金額不調整
    @Test
    func presentation_比例費用超出零至一範圍_夾限後儲存() async {
        // Given
        let original = LedgerOrder.fixture(id: "order-1", categories: ["美妝"])

        var draft = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        draft.draft.feeEntries = [
            OrderFeeEntry.fixture(
                name: "刷卡手續費",
                rateBase: .foreignCardPayment,
                value: Decimal.literal("-0.5")
            ),
            OrderFeeEntry.fixture(
                name: "平台手續費",
                rounding: .roundUp,
                value: 5,
                origin: .orderSource
            ),
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 150),
        ]

        var state = OrdersFeature.State(orders: [original])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.presentation.destination = .edit(draft)

        let savedOrders = LockIsolated<[LedgerOrder]>([])
        let savedBases = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrder = { order, base in
                savedOrders.withValue {
                    $0.append(order)
                }
                savedBases.withValue {
                    $0.append(base)
                }
            }
        }
        let expectedOrder = LedgerOrder.fixture(
            id: "order-1",
            categories: ["美妝"],
            feeEntries: [
                OrderFeeEntry.fixture(name: "刷卡手續費", rateBase: .foreignCardPayment, value: 0),
                OrderFeeEntry.fixture(
                    name: "平台手續費",
                    rounding: .roundUp,
                    value: 1,
                    origin: .orderSource
                ),
                OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 150),
            ]
        )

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
            $0.writes.pendingWriteCounts = [original.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.saved)
        #expect(savedOrders.value == [expectedOrder])
        #expect(savedBases.value == [original])
    }

    /// 驗證實收金額輸入負數時，儲存前調成 0
    @Test
    func presentation_實收金額輸入負值_夾限為零後儲存() async {
        // Given
        let original = LedgerOrder.fixture(id: "order-1", chargedAmount: 1_000, categories: ["美妝"])

        var draft = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        draft.draft.chargedAmount = -500

        var state = OrdersFeature.State(orders: [original])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.presentation.destination = .edit(draft)

        let savedOrders = LockIsolated<[LedgerOrder]>([])
        let savedBases = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrder = { order, base in
                savedOrders.withValue {
                    $0.append(order)
                }
                savedBases.withValue {
                    $0.append(base)
                }
            }
        }
        let expectedOrder = LedgerOrder.fixture(id: "order-1", chargedAmount: 0, categories: ["美妝"])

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
            $0.writes.pendingWriteCounts = [original.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.saved)
        #expect(savedOrders.value == [expectedOrder])
        #expect(savedBases.value == [original])
    }
}
