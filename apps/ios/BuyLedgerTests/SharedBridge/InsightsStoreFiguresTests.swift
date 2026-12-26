//
//  InsightsStoreFiguresTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// 經共用資料庫與分析頁的共用 Store 得到的成長率、成本結構與排行順序
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct InsightsStoreFiguresTests {

    // MARK: - Properties

    /// 測試當作現在的時間，和 `SharedLedgerTestSupport.withLedger` 的預設時鐘相同，2023 年 11 月
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    /// 落在上一個 12 個月期間的時間，2022 年 8 月
    private let previousPeriod = Date(timeIntervalSince1970: 1_660_000_000)

    // spectra-scenario: analytics-trend-comparison / A negative ratio rounds away from zero
    /// 驗證比值除不盡時捨入到小數十位，獲利由 300 降為 100 得 -0.6666666667
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("獲利由 300 降為 100 的比值捨入到小數十位")
    func profitChange_比值除不盡_捨入到小數十位() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [
                    LedgerOrder.fixture(id: "previous", date: previousPeriod, chargedAmount: 300),
                    LedgerOrder.fixture(id: "current", date: now, chargedAmount: 100),
                ],
                in: environment
            )

            // When
            let analytics = try #require(try await loadedAnalytics(in: environment))

            // Then
            #expect(analytics.profitChange == .ratio(Decimal.literal("-0.6666666667")))
            #expect(analytics.profitTrend == .down)
        }
    }

    // spectra-scenario: order-fee-items / Insights segments add up to the total cost
    /// 驗證同名費用跨訂單加總成一個區塊，來源國當地運費與商品成本各自一塊，各區塊相加等於總成本
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    /// - Note: 第二筆訂單的來源國當地運費為零
    @Test("各成本區塊相加等於總成本")
    func costSegments_同名費用跨訂單加總_區塊相加等於總成本() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let packaging = OrderFeeEntry.fixture(
                name: "包材費",
                calculation: .fixedAmount,
                value: 30
            )
            try await InsightsStoreTestSupport.save(
                orders: [
                    LedgerOrder.fixture(
                        id: "1",
                        date: now,
                        itemCost: 1_000,
                        foreignDomesticShipping: 33,
                        chargedAmount: 2_000,
                        feeEntries: [packaging]
                    ),
                    LedgerOrder.fixture(
                        id: "2",
                        date: now,
                        itemCost: 500,
                        chargedAmount: 1_000,
                        feeEntries: [packaging]
                    ),
                ],
                in: environment
            )

            // When
            let analytics = try #require(try await loadedAnalytics(in: environment))

            // Then
            #expect(
                analytics.costSegments.map(\.kind) == [
                    .itemCost,
                    .foreignDomesticShipping,
                    .fee(name: "包材費"),
                ]
            )
            #expect(analytics.costSegments.map(\.value) == [1_500, 33, 60])
            #expect(analytics.totalCost == Decimal(1_593))
        }
    }

    // spectra-scenario: order-category-assignment / Two categories with equal profit
    /// 驗證獲利相同的類別依名稱排列且名稱中的數字依數值比較，獲利較高的類別排在最前
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("獲利相同的類別依名稱中的數字排列")
    func categories_獲利相同_依名稱排列() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [
                    makeOrder(id: "1", category: "Item 10", profit: 500),
                    makeOrder(id: "2", category: "Item 2", profit: 500),
                    makeOrder(id: "3", category: "snacks", profit: 800),
                ],
                in: environment
            )

            // When
            let analytics = try #require(try await loadedAnalytics(in: environment))

            // Then
            #expect(analytics.categories.map(\.name) == ["snacks", "Item 2", "Item 10"])
            #expect(analytics.categories.map(\.profit) == [800, 500, 500])
        }
    }

    // spectra-scenario: order-category-assignment / Recomputing keeps the order of tied categories
    /// 驗證獲利相同的類別在來回切換期間重算二十次後，順序都相同
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    /// - Note: 選擇相同的期間不會重新計算，所以兩種期間輪流選擇
    @Test("獲利相同的類別重算二十次的順序都相同")
    func categories_多個類別獲利相同_重算後順序不變() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [7, 12, 3, 10, 1, 9, 5, 11, 2, 8, 6, 4].map {
                    makeOrder(id: "\($0)", category: "Item \($0)", profit: 500)
                },
                in: environment
            )
            let expectedNames = [
                "Item 1",
                "Item 2",
                "Item 3",
                "Item 4",
                "Item 5",
                "Item 6",
                "Item 7",
                "Item 8",
                "Item 9",
                "Item 10",
                "Item 11",
                "Item 12",
            ]
            let facade = environment.object.makeInsightsStore()
            defer { facade.close() }
            var results: [[String]] = []

            // When
            for index in 0..<20 {
                let range: InsightsDateRange = index.isMultiple(of: 2) ? .sixMonths : .twelveMonths
                facade.send(
                    intent: SharedPresentation.insights.InsightsIntent.RangeSelected(
                        range: range.sharedRange
                    )
                )
                let analytics = try #require(
                    try await InsightsStoreTestSupport.settledAnalytics(of: facade, range: range)
                )
                results.append(analytics.categories.map(\.name))
            }

            // Then
            #expect(results == Array(repeating: expectedNames, count: 20))
        }
    }

    // spectra-scenario: campaign-analytics-surfaces / Profit ranking is shown
    // spectra-scenario: campaign-analytics-surfaces / Profit ranking is shown / profit ranking order
    /// 驗證開團依毛利由高到低排列並排除沒有訂單的開團，名次由 1 起算，第一名比例為 1
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("開團依毛利由高到低排列，沒有訂單的開團不列入")
    func campaignRanks_依毛利遞減且排除無訂單開團_名次由一起算() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [
                    makeOrder(id: "1", campaign: "Camp-A", profit: 3_000),
                    makeOrder(id: "2", campaign: "Camp-B", profit: 1_200),
                    makeOrder(id: "3", campaign: "Camp-C", profit: 4_500),
                ],
                campaigns: ["Camp-A", "Camp-B", "Camp-C", "Camp-D"].map {
                    Campaign.fixture(id: $0, name: $0)
                },
                in: environment
            )

            // When
            let analytics = try #require(try await loadedAnalytics(in: environment))

            // Then
            let ranks = analytics.campaignRanks
            #expect(ranks.map(\.campaignName) == ["Camp-C", "Camp-A", "Camp-B"])
            #expect(ranks.map(\.rank) == [1, 2, 3])
            #expect(ranks.first?.ratio == 1.0)
        }
    }

    // spectra-scenario: campaign-analytics-surfaces / Campaigns with equal profit
    /// 驗證毛利相同的開團依名稱排列且名稱中的數字依數值比較，毛利較高的開團仍排在最前，名次依序編號
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("毛利相同的開團依名稱中的數字排列")
    func campaignRanks_毛利相同_依名稱排列() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [
                    makeOrder(id: "1", campaign: "Item 10", profit: 500),
                    makeOrder(id: "2", campaign: "Item 2", profit: 500),
                    makeOrder(id: "3", campaign: "Tea", profit: 800),
                ],
                campaigns: [
                    Campaign.fixture(id: "1", name: "Item 10"),
                    Campaign.fixture(id: "2", name: "Item 2"),
                    Campaign.fixture(id: "3", name: "Tea"),
                ],
                in: environment
            )

            // When
            let analytics = try #require(try await loadedAnalytics(in: environment))

            // Then
            let ranks = analytics.campaignRanks
            #expect(ranks.map(\.campaignName) == ["Tea", "Item 2", "Item 10"])
            #expect(ranks.map(\.rank) == [1, 2, 3])
        }
    }

    // spectra-scenario: campaign-analytics-surfaces / Campaigns with equal profit and the same name
    /// 驗證毛利與名稱都相同的開團依編號的位元組順序排列，不沿用寫入的順序
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("毛利與名稱都相同的開團依編號排列")
    func campaignRanks_毛利與名稱都相同_依編號排列() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await InsightsStoreTestSupport.save(
                orders: [makeOrder(id: "1", campaign: "Tea", profit: 500)],
                campaigns: ["b", "a2", "A", "a10"].map { Campaign.fixture(id: $0, name: "Tea") },
                in: environment
            )

            // When
            let analytics = try #require(try await loadedAnalytics(in: environment))

            // Then
            #expect(analytics.campaignRanks.map(\.id) == ["A", "a10", "a2", "b"])
        }
    }

    // spectra-scenario: campaign-analytics-surfaces / Campaigns with equal profit whose names differ in Unicode form
    /// 驗證名稱只差 Unicode 形式且毛利相同的開團依名稱的 Unicode 純量值排列，不直接改比編號
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    /// - Note: 分解形式以 U+304B 開頭，排在 U+304C 之前；比對訂單時兩種形式視為同名，所以都計入同一筆訂單
    @Test("名稱只差 Unicode 形式的開團依純量值排列")
    func campaignRanks_名稱只差Unicode形式_依純量值排列() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let composed = "\u{304C}"
            let decomposed = "\u{304B}\u{3099}"
            try await InsightsStoreTestSupport.save(
                orders: [makeOrder(id: "1", campaign: composed, profit: 500)],
                campaigns: [
                    Campaign.fixture(id: "1", name: composed),
                    Campaign.fixture(id: "2", name: decomposed),
                ],
                in: environment
            )

            // When
            let analytics = try #require(try await loadedAnalytics(in: environment))

            // Then
            let ranks = analytics.campaignRanks
            #expect(ranks.map(\.id) == ["2", "1"])
            #expect(ranks.map(\.profit) == [500, 500])
        }
    }
}

// MARK: - Private Method

private extension InsightsStoreFiguresTests {

    /// 建立分析頁的共用 Store，等到過去 12 個月的統計算完
    ///
    /// - Parameter environment: 已寫入資料的共用物件
    /// - Returns: 過去 12 個月的統計；沒有訂單或讀取失敗時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    func loadedAnalytics(
        in environment: KotlinReference<SharedEnvironment>
    ) async throws -> InsightsAnalytics? {
        let facade = environment.object.makeInsightsStore()
        defer { facade.close() }
        return try await InsightsStoreTestSupport.settledAnalytics(of: facade)
    }

    /// 建立只屬於一個類別、沒有成本的訂單，獲利等於收款金額
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - category: 商品類別
    ///   - profit: 訂單獲利
    /// - Returns: 訂單
    func makeOrder(id: String, category: String, profit: Decimal) -> LedgerOrder {
        LedgerOrder.fixture(id: id, date: now, chargedAmount: profit, categories: [category])
    }

    /// 建立只屬於一個開團、沒有成本的訂單，毛利等於收款金額
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - campaign: 開團名稱
    ///   - profit: 訂單毛利
    /// - Returns: 訂單
    func makeOrder(id: String, campaign: String, profit: Decimal) -> LedgerOrder {
        LedgerOrder.fixture(id: id, date: now, chargedAmount: profit, campaignNames: [campaign])
    }
}
