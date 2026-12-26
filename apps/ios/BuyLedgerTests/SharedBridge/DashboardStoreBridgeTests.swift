//
//  DashboardStoreBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// Swift 端經外觀類別使用總覽頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DashboardStoreBridgeTests {

    // MARK: - Properties

    /// 測試當作現在的時間，和 `SharedLedgerTestSupport.withLedger` 的預設時鐘相同，台北時間 2023-11-15 週三
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    /// 驗證建立後是載入中，讀到訂單與開團後顯示本月的統計、進行中的開團與近期訂單
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("讀到訂單與開團後顯示本月的統計")
    func makeDashboardStore_寫入訂單與開團_顯示本月的統計() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [
                    LedgerOrder.fixture(
                        id: "1",
                        date: now,
                        itemCost: 200,
                        chargedAmount: 1_000,
                        campaignNames: ["春季團"]
                    ),
                ],
                campaigns: [.fixture(id: "campaign-1", name: "春季團")],
                in: environment
            )

            // When
            let facade = environment.object.makeDashboardStore()
            defer { facade.close() }
            let initialState = DashboardViewState(
                facade.currentState(),
                reader: .failingOnUnreadable
            )
            let overview = try #require(try await settledOverview(of: facade))

            // Then
            #expect(initialState.content == .loading)
            #expect(overview.calculatedAt == now)
            #expect(overview.month.revenue == Decimal(1_000))
            #expect(overview.month.cost == Decimal(200))
            #expect(overview.month.profit == Decimal(800))
            #expect(overview.month.orderCount == 1)
            #expect(overview.profitTrend.last == 800)
            #expect(overview.ongoingCampaigns.map(\.name) == ["春季團"])
            #expect(overview.ongoingCampaigns.map(\.receivables) == [Decimal(1_000)])
            #expect(overview.recentOrders.map(\.id) == ["1"])
        }
    }

    /// 驗證共用資料庫沒有訂單時顯示首次使用畫面
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("沒有訂單時顯示首次使用畫面")
    func makeDashboardStore_沒有訂單_顯示首次使用畫面() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeDashboardStore()
            defer { facade.close() }

            // When
            let content = try await settledContent(of: facade)

            // Then
            #expect(content == DashboardViewState.Content.onboarding)
        }
    }

    /// 驗證重試沒有輸出，點選開團與全部訂單各交出一個輸出，依送出的順序取得，而且只能取走一次
    ///
    /// - Throws: 建立資料庫失敗時丟出錯誤
    @Test("重試沒有輸出，點開團與全部訂單依序交出輸出")
    func send_重試與點選開團_依序交出輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeDashboardStore()
            defer { facade.close() }

            // When
            facade.send(intent: SharedPresentation.dashboard.DashboardIntent.RetryRequested.shared)
            facade.send(
                intent: SharedPresentation.dashboard.DashboardIntent.CampaignTapped(name: "春季團")
            )
            facade.send(intent: SharedPresentation.dashboard.DashboardIntent.AllOrdersTapped.shared)
            let outputs = facade.takeOutputs().map { DashboardViewOutput($0) }
            let remaining = facade.takeOutputs().map { DashboardViewOutput($0) }

            // Then
            #expect(
                outputs == [
                    .navigate(.allCampaigns),
                    .navigate(.allOrders),
                ]
            )
            #expect(remaining == [])
        }
    }

    // spectra-scenario: shared-presentation-store / An order changes while another tab is on screen
    // spectra-scenario: shared-presentation-store / The tab returns after a change
    // spectra-scenario: shared-presentation-store / The order count badge follows a change
    /// 驗證分頁不在畫面上時，新增的訂單只更新進行中的筆數；回到畫面才換成新的統計
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("分頁不在畫面上時新增訂單，回到畫面才換成新的統計")
    func send_分頁不在畫面上時新增訂單_回到畫面才更新統計() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [makeOrder(id: "1")],
                campaigns: [],
                in: environment
            )
            let facade = environment.object.makeDashboardStore()
            defer { facade.close() }
            _ = try await settledOverview(of: facade)
            facade.send(
                intent: SharedPresentation.dashboard.DashboardIntent.TabVisibilityChanged(
                    isVisible: false
                )
            )

            // When
            try await InsightsStoreTestSupport.save(
                orders: [makeOrder(id: "2")],
                campaigns: [],
                in: environment
            )
            let hidden = try await firstState(of: facade) { $0.activeOrderCount == 2 }
            facade.send(
                intent: SharedPresentation.dashboard.DashboardIntent.TabVisibilityChanged(
                    isVisible: true
                )
            )
            let returned = try await firstState(of: facade) { $0.monthOrderCount == 2 }

            // Then
            #expect(hidden?.monthOrderCount == 1)
            #expect(returned?.activeOrderCount == 2)
        }
    }
}

// MARK: - Private Method

private extension DashboardStoreBridgeTests {

    /// 建立今天的訂單，計入本月也算進行中
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 訂單
    func makeOrder(id: String) -> LedgerOrder {
        .fixture(id: id, date: now, chargedAmount: 1_000)
    }

    /// 等到第一個符合條件的狀態
    ///
    /// - Parameters:
    ///   - facade: 總覽頁的共用 Store
    ///   - isExpected: 是否為要等的狀態
    /// - Returns: 符合條件的狀態；串流提早結束時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    func firstState(
        of facade: SharedPresentation.dashboard.DashboardStoreFacade,
        where isExpected: (DashboardViewState) -> Bool
    ) async throws -> DashboardViewState? {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = DashboardViewState(state, reader: .failingOnUnreadable)
            if isExpected(viewState) {
                return viewState
            }
        }
        return nil
    }

    /// 等到讀取有結果，數值讀不懂時測試失敗
    ///
    /// - Parameter facade: 總覽頁的共用 Store
    /// - Returns: 統計、首次使用畫面或失敗；串流提早結束時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    func settledContent(
        of facade: SharedPresentation.dashboard.DashboardStoreFacade
    ) async throws -> DashboardViewState.Content? {
        for try await state in facade.state.asAsyncSequence() {
            let content = DashboardViewState(state, reader: .failingOnUnreadable).content
            if content != .loading {
                return content
            }
        }
        return nil
    }

    /// 等到讀取有結果，取出有訂單時的統計
    ///
    /// - Parameter facade: 總覽頁的共用 Store
    /// - Returns: 統計；沒有訂單、讀取失敗或串流提早結束時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    func settledOverview(
        of facade: SharedPresentation.dashboard.DashboardStoreFacade
    ) async throws -> DashboardOverview? {
        guard case .overview(let overview) = try await settledContent(of: facade) else {
            return nil
        }
        return overview
    }
}

private extension DashboardViewState {

    /// 本月計入營收的訂單筆數；沒有統計時為 `nil`
    var monthOrderCount: Int? {
        guard case .overview(let overview) = content else {
            return nil
        }
        return overview.month.orderCount
    }
}
