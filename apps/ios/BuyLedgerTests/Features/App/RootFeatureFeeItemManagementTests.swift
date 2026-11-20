//
//  RootFeatureFeeItemManagementTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的端到端測試，驗證費用項目管理改寫訂單後，委派經更多頁轉到根畫面並替換記憶體內的訂單
@MainActor
struct RootFeatureFeeItemManagementTests {

    /// 驗證費用項目管理的改寫委派經更多頁轉到根畫面後，根畫面送出替換請求，記憶體內對應的訂單換成交易回傳的版本
    ///
    /// - Throws: 找不到費用項目管理的堆疊識別碼時由 `#require` 丟出
    @Test
    func more_費用項目管理改寫訂單_經更多頁轉送後替換記憶體訂單() async throws {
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
        var initial = RootFeatureTestSupport.makeIsolatedRootState {
            CampaignIntegrationTestSupport.makeRootState(campaigns: [], orders: [orderA, orderB])
        }
        initial.more.path.append(.feeItemManagement(FeeItemManagementFeature.State()))
        let id = try #require(initial.more.path.ids.first)
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(TestDependencies.fixedNow)
            $0.calendar = TestDependencies.fixedCalendar
        }

        // When
        // 更多頁的路徑轉送全程同步，共享訂單的變更在觸發的 send 內即已完成
        await store.send(
            .more(
                .path(
                    .element(
                        id: id,
                        action: .feeItemManagement(.delegate(.feeItemOrdersRewritten([rewrittenA])))
                    )
                )
            )
        ) {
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
        await store.receive(\.more.delegate.feeItemOrdersRewritten, [rewrittenA])
        await store.receive(\.orders.rootRequest.storedOrdersApply, [rewrittenA])
        await store.receive(\.orders.writes.storedOrdersApplyRequested, [rewrittenA]) {
            $0.dashboard.orders = [rewrittenA, orderB]
            $0.insights.orders = [rewrittenA, orderB]
        }
        await store.finish()
        #expect(store.state.orders.orders == [rewrittenA, orderB])
    }
}
