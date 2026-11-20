//
//  OrderWritesFeatureStoredOrdersTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderWritesFeature` 的單元測試，以 `TestStore` 驗證套用主檔交易回傳的訂單時，原樣替換現存訂單
@MainActor
struct OrderWritesFeatureStoredOrdersTests {

    // MARK: - Properties

    /// 改寫前訂單上的一筆固定金額費用
    private let originalEntry = OrderFeeEntry(
        name: "運費補貼",
        calculation: .fixedAmount,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        value: 20,
        origin: .other
    )

    /// 改寫後訂單上合成的固定金額費用
    private let rewrittenEntry = OrderFeeEntry(
        name: "包材費",
        calculation: .fixedAmount,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        value: 50,
        origin: .other
    )

    /// 驗證依編號以回傳的訂單原樣替換現存訂單，費用清單採用回傳的值，其餘訂單與順序不變
    @Test
    func storedOrdersApplyRequested_訂單已改寫_依編號原樣替換且保留順序() async {
        // Given
        let first = LedgerOrder.fixture(id: "A")
        let second = LedgerOrder.fixture(id: "B", feeEntries: [originalEntry])
        let third = LedgerOrder.fixture(id: "C")
        let rewritten = LedgerOrder.fixture(id: "B", feeEntries: [rewrittenEntry])
        let initial = OrderWritesFeatureTestSupport.makeCascadeState(orders: [first, second, third])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        }

        // When
        await store.send(.storedOrdersApplyRequested([rewritten])) {
            $0.$orders.withLock {
                $0 = [first, rewritten, third]
            }
        }

        // Then
        await store.finish()
        #expect(store.state.orders[1].feeEntries == [rewrittenEntry])
    }

    /// 驗證回傳的訂單在等待期間已被刪除 (現存清單沒有該編號) 時，不重新加入清單
    @Test
    func storedOrdersApplyRequested_包含已刪除的訂單_不加回清單() async {
        // Given
        let kept = LedgerOrder.fixture(id: "A", feeEntries: [originalEntry])
        let deleted = LedgerOrder.fixture(id: "DELETED", feeEntries: [rewrittenEntry])
        let rewritten = LedgerOrder.fixture(id: "A", feeEntries: [rewrittenEntry])
        let initial = OrderWritesFeatureTestSupport.makeCascadeState(orders: [kept])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        }

        // When
        await store.send(.storedOrdersApplyRequested([deleted, rewritten])) {
            $0.$orders.withLock {
                $0 = [rewritten]
            }
        }

        // Then
        await store.finish()
    }

    /// 驗證回傳的訂單含重複編號時不中止，採用後面出現的那一筆
    @Test
    func storedOrdersApplyRequested_回傳的訂單編號重複_採用後面出現的那一筆() async {
        // Given
        let order = LedgerOrder.fixture(id: "A", feeEntries: [originalEntry])
        let firstReturned = LedgerOrder.fixture(id: "A", notes: "先出現")
        let lastReturned = LedgerOrder.fixture(id: "A", notes: "後出現")
        let initial = OrderWritesFeatureTestSupport.makeCascadeState(orders: [order])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        }

        // When
        await store.send(.storedOrdersApplyRequested([firstReturned, lastReturned])) {
            $0.$orders.withLock {
                $0 = [lastReturned]
            }
        }

        // Then
        await store.finish()
    }

    /// 驗證沒有回傳任何訂單時，現存訂單原樣保留
    @Test
    func storedOrdersApplyRequested_沒有回傳訂單_現存訂單不變() async {
        // Given
        let order = LedgerOrder.fixture(id: "A", feeEntries: [originalEntry])
        let initial = OrderWritesFeatureTestSupport.makeCascadeState(orders: [order])
        let store = TestStore(initialState: initial) {
            OrderWritesFeature()
        }

        // When
        await store.send(.storedOrdersApplyRequested([]))

        // Then
        await store.finish()
        #expect(store.state.orders == [order])
    }
}
