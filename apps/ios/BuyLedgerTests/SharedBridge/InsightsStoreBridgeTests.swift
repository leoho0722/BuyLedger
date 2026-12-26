//
//  InsightsStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用分析頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct InsightsStoreBridgeTests {

    // MARK: - Properties

    /// 測試當作現在的時間，和 `SharedLedgerTestSupport.withLedger` 的預設時鐘相同，台北時間 2023-11-15 週三
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    /// 驗證建立後是載入中，讀到訂單與開團後顯示過去 12 個月的統計、開團排行與熱力圖
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("讀到訂單與開團後顯示過去 12 個月的統計")
    func makeInsightsStore_寫入訂單與開團_顯示過去十二個月的統計() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [
                    LedgerOrder.fixture(
                        id: "1",
                        date: now,
                        itemCost: 200,
                        chargedAmount: 1_000,
                        categories: ["美妝"],
                        campaignNames: ["春季團"]
                    ),
                ],
                campaigns: [.fixture(id: "campaign-1", name: "春季團")],
                in: environment
            )

            // When
            let facade = environment.object.makeInsightsStore()
            defer { facade.close() }
            let initialState = InsightsViewState(
                facade.currentState(),
                reader: .failingOnUnreadable
            )
            let analytics = try #require(
                try await InsightsStoreTestSupport.settledAnalytics(of: facade)
            )

            // Then
            #expect(initialState.content == .loading)
            #expect(initialState.selectedRange == .twelveMonths)
            #expect(analytics.trend.count == 12)
            #expect(
                analytics.trend.last == InsightsTrendBucket(label: "23/11", profit: 800)
            )
            #expect(analytics.totalProfit == Decimal(800))
            #expect(analytics.profitChange == .noComparison)
            #expect(
                analytics.categories == [InsightsCategory(name: "美妝", profit: 800, ratio: 1)]
            )
            #expect(analytics.costSegments.map(\.kind) == [.itemCost])
            #expect(analytics.totalCost == Decimal(200))
            #expect(
                analytics.campaignRanks == [
                    CampaignProfitRank(
                        id: "campaign-1",
                        rank: 1,
                        campaignName: "春季團",
                        profit: 800,
                        ratio: 1
                    ),
                ]
            )
            #expect(
                analytics.heatmap == InsightsHeatmap(
                    cells: [InsightsHeatmap.Key(week: 7, weekday: 2): 1],
                    maxCount: 1
                )
            )
        }
    }

    /// 驗證共用資料庫沒有訂單時顯示空狀態
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("沒有訂單時顯示空狀態")
    func makeInsightsStore_沒有訂單_顯示空狀態() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeInsightsStore()
            defer { facade.close() }

            // When
            let content = try await InsightsStoreTestSupport.settledContent(of: facade)

            // Then
            #expect(content == InsightsViewState.Content.empty)
        }
    }

    /// 驗證選擇期間後選擇器的期間立即改變，之後走勢換成新期間的逐日資料
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("選擇過去 30 天後走勢換成逐日資料")
    func send_選擇過去30天_走勢換成逐日資料() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [LedgerOrder.fixture(id: "1", date: now, chargedAmount: 1_000)],
                in: environment
            )
            let facade = environment.object.makeInsightsStore()
            defer { facade.close() }
            _ = try await InsightsStoreTestSupport.settledContent(of: facade)

            // When
            facade.send(
                intent: SharedPresentation.insights.InsightsIntent.RangeSelected(
                    range: .THIRTY_DAYS
                )
            )
            let selectedRange = InsightsViewState(
                facade.currentState(),
                reader: .failingOnUnreadable
            ).selectedRange
            let analytics = try #require(
                try await InsightsStoreTestSupport.settledAnalytics(
                    of: facade,
                    range: .thirtyDays
                )
            )

            // Then
            #expect(selectedRange == .thirtyDays)
            #expect(analytics.trend.count == 30)
            #expect(analytics.trend.last == InsightsTrendBucket(label: "11/15", profit: 1_000))
        }
    }

    /// 驗證統計顯示中新增訂單時直接換成新的統計，不回到載入中
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("顯示中新增訂單時直接換成新的統計")
    func state_顯示中新增訂單_直接換成新的統計() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [LedgerOrder.fixture(id: "1", date: now, chargedAmount: 1_000)],
                in: environment
            )
            let facade = environment.object.makeInsightsStore()
            defer { facade.close() }
            _ = try await InsightsStoreTestSupport.settledContent(of: facade)
            var contents: [InsightsViewState.Content] = []

            // When
            try await InsightsStoreTestSupport.save(
                orders: [LedgerOrder.fixture(id: "2", date: now, chargedAmount: 500)],
                in: environment
            )
            for try await state in facade.state.asAsyncSequence() {
                let content = InsightsViewState(state, reader: .failingOnUnreadable).content
                contents.append(content)
                if case .analytics(let analytics) = content, analytics.totalProfit == 1_500 {
                    break
                }
            }

            // Then
            #expect(!contents.contains(.loading))
        }
    }

    /// 驗證畫面出現沒有輸出，點選類別後收到輸出通知，輸出只能取走一次
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("點類別後取得一次導覽輸出，畫面出現沒有輸出")
    func send_畫面出現後點類別_只取得一次導覽輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeInsightsStore()
            defer { facade.close() }
            var outputCount: Int64 = 0

            // When
            facade.send(intent: SharedPresentation.insights.InsightsIntent.ScreenAppeared.shared)
            facade.send(
                intent: SharedPresentation.insights.InsightsIntent.CategoryTapped(name: "美妝")
            )
            for try await count in facade.outputSequence.asAsyncSequence() {
                if count > 0 {
                    outputCount = count
                    break
                }
            }
            let outputs = facade.takeOutputs().map { InsightsViewOutput($0) }
            let remaining = facade.takeOutputs().map { InsightsViewOutput($0) }

            // Then
            #expect(outputCount == 1)
            #expect(outputs == [.navigate(.ordersOfCategory(categoryName: "美妝"))])
            #expect(remaining == [])
        }
    }

    /// 驗證重試沒有輸出，點選開團與點選類別各交出一個輸出，依送出的順序取得
    ///
    /// - Throws: 建立資料庫失敗時丟出錯誤
    @Test("重試沒有輸出，點開團與點類別依序交出輸出")
    func send_重試與點選_依序交出輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeInsightsStore()
            defer { facade.close() }

            // When
            facade.send(intent: SharedPresentation.insights.InsightsIntent.RetryRequested.shared)
            facade.send(
                intent: SharedPresentation.insights.InsightsIntent.CampaignTapped(name: "春季團")
            )
            facade.send(
                intent: SharedPresentation.insights.InsightsIntent.CategoryTapped(name: "美妝")
            )
            let outputs = facade.takeOutputs().map { InsightsViewOutput($0) }

            // Then
            #expect(
                outputs == [
                    .navigate(.allCampaigns),
                    .navigate(.ordersOfCategory(categoryName: "美妝")),
                ]
            )
        }
    }

    /// 驗證關閉後丟棄還沒取走的輸出，再送出意圖不改變狀態也沒有輸出
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("關閉後沒有輸出而且送出意圖沒有作用")
    func close_關閉後_沒有輸出而且送出意圖沒有作用() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeInsightsStore()
            _ = try await InsightsStoreTestSupport.settledContent(of: facade)
            facade.send(
                intent: SharedPresentation.insights.InsightsIntent.CampaignTapped(name: "春季團")
            )

            // When
            facade.close()
            facade.send(
                intent: SharedPresentation.insights.InsightsIntent.RangeSelected(
                    range: .THIRTY_DAYS
                )
            )
            facade.send(
                intent: SharedPresentation.insights.InsightsIntent.CategoryTapped(name: "美妝")
            )
            let outputs = facade.takeOutputs().map { InsightsViewOutput($0) }
            facade.close()

            // Then
            let viewState = InsightsViewState(facade.currentState(), reader: .failingOnUnreadable)
            #expect(outputs == [])
            #expect(viewState == InsightsViewState(selectedRange: .twelveMonths, content: .empty))
        }
    }
}
