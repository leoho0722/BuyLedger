//
//  InsightsStoreParityTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// 分析頁統計的對照測試：`insights-stats` 的訂單與開團寫進共用資料庫，經分析頁的共用 Store 讀出
///
/// - Note: 讀取沒有結果時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(2)))
struct InsightsStoreParityTests {

    /// 驗證對照檔每個案例經共用資料庫算出的走勢、排行、成本與熱力圖，順序與金額都和對照檔相同
    ///
    /// - Throws: 讀取對照檔、建立資料庫或寫入資料失敗時丟出錯誤
    /// - Note: 沒有訂單的案例在畫面上是空狀態，不比對數字
    /// - Note: 比例只決定進度條長度，容許最後幾位的浮點誤差
    @Test("對照檔每個案例算出的統計，順序與金額都相同")
    func makeInsightsStore_對照檔的案例_統計和對照檔相同() async throws {
        // Given
        let fixture = try loadFixture()
        try #require(fixture.subject == "insights-stats")
        try #require(!fixture.cases.isEmpty)

        for parityCase in fixture.cases {
            let caseName = parityCase.name
            let input = parityCase.input
            let expected = parityCase.expected
            let range = try #require(InsightsDateRange(rawValue: input.range), "\(caseName)")
            try await SharedLedgerTestSupport.withLedger(
                clockEpochMillis: input.nowEpochMillis.value,
                timeZoneID: input.timeZone,
                firstWeekday: input.firstWeekday
            ) { @MainActor environment in
                try await InsightsStoreTestSupport.save(
                    orders: input.orders.map(\.ledgerOrder),
                    campaigns: input.campaigns.map(\.campaign),
                    in: environment
                )

                // When
                let content = try await loadedContent(in: environment, range: range)

                // Then
                guard !input.orders.isEmpty else {
                    #expect(content == InsightsViewState.Content.empty, "\(caseName)")
                    return
                }
                guard case .analytics(let analytics) = content else {
                    Issue.record("沒有讀到統計：\(caseName)")
                    return
                }
                expectSameFigures(analytics, expected, caseName: caseName)
                expectSameRatios(
                    analytics.categories.map(\.ratio),
                    expected.categories.map(\.ratio),
                    caseName: caseName
                )
                expectSameRatios(
                    analytics.campaignRanks.map(\.ratio),
                    expected.campaignRanking.map(\.ratio),
                    caseName: caseName
                )
            }
        }
    }
}

// MARK: - Nested Types

private extension InsightsStoreParityTests {

    /// 一個案例的輸入
    struct Input: Decodable, Sendable {

        /// 全部開團
        let campaigns: [ParityCampaign]

        /// 每週的第一天，1 是週日
        let firstWeekday: Int32

        /// 當作現在的時間
        let nowEpochMillis: EpochMilliseconds

        /// 全部訂單
        let orders: [ParityOrder]

        /// 趨勢期間的 raw value
        let range: String

        /// 時區的 IANA 名稱
        let timeZone: String
    }

    /// 一個案例的預期結果
    struct Expected: Decodable, Sendable {

        /// 開團毛利排行，由高到低
        let campaignRanking: [CampaignRank]

        /// 類別獲利排行，由高到低，獲利相同時依名稱
        let categories: [Category]

        /// 成本結構，依畫面的排列順序
        let costSegments: [CostSegment]

        /// 下單熱力圖
        let heatmap: Heatmap

        /// 全部期間的總成本
        let totalCost: CanonicalDecimal

        /// 期間內的獲利
        let totalProfit: CanonicalDecimal

        /// 走勢圖的每一段，由舊到新
        let trendBuckets: [TrendBucket]

        /// 獲利相對上一個等長期間的成長率，沒有比較值時為 `nil`
        let trendRatio: CanonicalDecimal?
    }

    /// 開團毛利排行的一列
    struct CampaignRank: Decodable, Sendable {

        /// 開團名稱
        let campaignName: String

        /// 開團識別碼
        let id: String

        /// 毛利
        let profit: CanonicalDecimal

        /// 名次，由 1 起算
        let rank: Int

        /// 相對於第一名的比例
        let ratio: Double
    }

    /// 類別獲利排行的一列
    struct Category: Decodable, Sendable {

        /// 類別名稱，已去頭尾空白
        let name: String

        /// 累計獲利
        let profit: CanonicalDecimal

        /// 相對於第一名的比例
        let ratio: Double
    }

    /// 成本結構的一個區塊
    struct CostSegment: Decodable, Sendable {

        /// 金額
        let amount: CanonicalDecimal

        /// 區塊的識別字串
        let id: String
    }

    /// 下單熱力圖
    struct Heatmap: Decodable, Sendable {

        /// 有訂單的格子
        let cells: [HeatmapCell]

        /// 單日最高筆數
        let maxCount: Int
    }

    /// 下單熱力圖的一格
    struct HeatmapCell: Decodable, Sendable {

        /// 訂單筆數
        let count: Int

        /// 第幾週，0 為最早、7 為本週
        let week: Int

        /// 星期幾，0 為週一、6 為週日
        let weekday: Int
    }

    /// 走勢圖的一段
    struct TrendBucket: Decodable, Sendable {

        /// 期間的標籤
        let label: String

        /// 期間內的獲利
        let profit: CanonicalDecimal
    }
}

private extension InsightsStoreParityTests.Expected {

    /// 對照檔的走勢在畫面上應有的值
    var trend: [InsightsTrendBucket] {
        trendBuckets.map { InsightsTrendBucket(label: $0.label, profit: $0.profit.value) }
    }

    /// 對照檔的成長率在畫面上應有的值
    var profitChange: InsightsAnalytics.ProfitChange {
        trendRatio.map { InsightsAnalytics.ProfitChange.ratio($0.value) } ?? .noComparison
    }
}

private extension InsightsStoreParityTests.Heatmap {

    /// 對照檔的熱力圖在畫面上應有的值
    var heatmap: InsightsHeatmap {
        var counts: [InsightsHeatmap.Key: Int] = [:]
        for cell in cells {
            counts[InsightsHeatmap.Key(week: cell.week, weekday: cell.weekday)] = cell.count
        }
        return InsightsHeatmap(cells: counts, maxCount: maxCount)
    }
}

// MARK: - Private Method

private extension InsightsStoreParityTests {

    /// 讀出提交的 `insights-stats` 對照檔
    ///
    /// - Returns: 對照檔的內容
    /// - Throws: 檔案讀不到或內容和型別不符時丟出錯誤
    func loadFixture() throws -> ParityFixture<Input, Expected> {
        let url = TestPaths.iosRoot
            .appending(path: "../../shared/fixtures/parity/insights-stats.json")
            .standardized
        return try JSONDecoder().decode(
            ParityFixture<Input, Expected>.self,
            from: Data(contentsOf: url)
        )
    }

    /// 建立分析頁的共用 Store 並選擇期間，等到這個期間的結果
    ///
    /// - Parameters:
    ///   - environment: 已寫入資料的共用物件
    ///   - range: 案例的趨勢期間
    /// - Returns: 統計、空狀態或失敗；串流提早結束時為 `nil`
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    func loadedContent(
        in environment: KotlinReference<SharedEnvironment>,
        range: InsightsDateRange
    ) async throws -> InsightsViewState.Content? {
        let facade = environment.object.makeInsightsStore()
        defer { facade.close() }
        facade.send(
            intent: SharedPresentation.insights.InsightsIntent.RangeSelected(
                range: range.sharedRange
            )
        )
        return try await InsightsStoreTestSupport.settledContent(of: facade, range: range)
    }

    /// 比對名稱、順序、金額與筆數；讀不懂的金額會少一筆，比對不相同
    ///
    /// - Parameters:
    ///   - analytics: 共用 Store 算出的統計
    ///   - expected: 對照檔的結果
    ///   - caseName: 失敗時顯示的案例名稱
    func expectSameFigures(
        _ analytics: InsightsAnalytics,
        _ expected: Expected,
        caseName: String
    ) {
        #expect(analytics.trend == expected.trend, "\(caseName)")
        #expect(analytics.totalProfit == expected.totalProfit.value, "\(caseName)")
        #expect(analytics.profitChange == expected.profitChange, "\(caseName)")

        #expect(analytics.categories.map(\.name) == expected.categories.map(\.name), "\(caseName)")
        #expect(
            analytics.categories.compactMap(\.profit) == expected.categories.map(\.profit.value),
            "\(caseName)"
        )

        #expect(
            analytics.costSegments.map(\.kind.identifier) == expected.costSegments.map(\.id),
            "\(caseName)"
        )
        #expect(
            analytics.costSegments.compactMap(\.value)
                == expected.costSegments.map(\.amount.value),
            "\(caseName)"
        )
        #expect(analytics.totalCost == expected.totalCost.value, "\(caseName)")

        let ranks = analytics.campaignRanks
        #expect(ranks.map(\.id) == expected.campaignRanking.map(\.id), "\(caseName)")
        #expect(ranks.map(\.rank) == expected.campaignRanking.map(\.rank), "\(caseName)")
        #expect(
            ranks.map(\.campaignName) == expected.campaignRanking.map(\.campaignName),
            "\(caseName)"
        )
        #expect(
            ranks.compactMap(\.profit) == expected.campaignRanking.map(\.profit.value),
            "\(caseName)"
        )

        #expect(analytics.heatmap == expected.heatmap.heatmap, "\(caseName)")
    }

    /// 比對進度條的比例，容許相對誤差 1e-12
    ///
    /// - Parameters:
    ///   - ratios: 共用 Store 算出的比例
    ///   - expected: 對照檔的比例
    ///   - caseName: 失敗時顯示的案例名稱
    func expectSameRatios(_ ratios: [Double], _ expected: [Double], caseName: String) {
        #expect(ratios.count == expected.count, "\(caseName)")
        for (ratio, expectedRatio) in zip(ratios, expected) {
            #expect(abs(ratio - expectedRatio) <= abs(expectedRatio) * 1e-12, "\(caseName)")
        }
    }
}
