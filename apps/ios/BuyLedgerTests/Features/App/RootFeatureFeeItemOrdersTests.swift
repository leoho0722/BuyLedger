//
//  RootFeatureFeeItemOrdersTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 TestStore 驗證費用項目改名或合併後，交易回傳的訂單如何原樣替換記憶體內的訂單
@MainActor
struct RootFeatureFeeItemOrdersTests {

    /// 驗證收到費用項目改名的委派後，Root 只替換記憶體內對應的訂單，其他訂單與寫入服務不受影響
    ///
    /// - Note: 共用訂單的變更在送出時核對，各頁的訂單副本在處理替換請求時才更新
    @Test
    func more_費用項目改名回傳訂單_原樣替換對應訂單且不重做合成() async {
        // Given
        let orderA = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: RootFeatureTestSupport.entriesBeforeMerge()
        )
        let orderB = LedgerOrder.fixture(
            id: "B",
            chargedAmount: 1770,
            feeEntries: RootFeatureTestSupport.entriesBeforeMerge()
        )
        let rewrittenA = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [RootFeatureTestSupport.combinedEntry()]
        )
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            CampaignIntegrationTestSupport.makeRootState(campaigns: [], orders: [orderA, orderB])
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(TestDependencies.fixedNow)
            $0.calendar = TestDependencies.fixedCalendar
        }

        // When
        await store.send(.more(.delegate(.feeItemOrdersRewritten([rewrittenA])))) {
            $0.orders.$orders.withLock {
                $0 = [rewrittenA, orderB]
            }
            $0.campaigns.$orders.withLock {
                $0 = [rewrittenA, orderB]
            }
            $0.more.$orders.withLock {
                $0 = [rewrittenA, orderB]
            }
        }

        // Then
        await store.receive(\.orders.rootRequest.storedOrdersApply, [rewrittenA])
        await store.receive(\.orders.writes.storedOrdersApplyRequested, [rewrittenA]) {
            $0.dashboard.orders = [rewrittenA, orderB]
            $0.insights.orders = [rewrittenA, orderB]
        }
        await store.finish()
        #expect(store.state.orders.orders == [rewrittenA, orderB])
    }

    /// 驗證交易回傳的訂單在等待期間已被刪除時，不會被加回記憶體內的訂單清單
    @Test
    func more_費用項目改名回傳已刪除的訂單_不加回記憶體清單() async {
        // Given
        let orderA = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: RootFeatureTestSupport.entriesBeforeMerge()
        )
        let deleted = LedgerOrder.fixture(
            id: "DELETED",
            feeEntries: [RootFeatureTestSupport.combinedEntry()]
        )
        let rewrittenA = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [RootFeatureTestSupport.combinedEntry()]
        )
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            CampaignIntegrationTestSupport.makeRootState(campaigns: [], orders: [orderA])
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(TestDependencies.fixedNow)
            $0.calendar = TestDependencies.fixedCalendar
        }

        // When
        await store.send(.more(.delegate(.feeItemOrdersRewritten([deleted, rewrittenA])))) {
            $0.orders.$orders.withLock {
                $0 = [rewrittenA]
            }
            $0.campaigns.$orders.withLock {
                $0 = [rewrittenA]
            }
            $0.more.$orders.withLock {
                $0 = [rewrittenA]
            }
        }

        // Then
        await store.receive(\.orders.rootRequest.storedOrdersApply, [deleted, rewrittenA])
        await store.receive(\.orders.writes.storedOrdersApplyRequested, [deleted, rewrittenA]) {
            $0.dashboard.orders = [rewrittenA]
            $0.insights.orders = [rewrittenA]
        }
        await store.finish()
        #expect(store.state.orders.orders == [rewrittenA])
    }
}
