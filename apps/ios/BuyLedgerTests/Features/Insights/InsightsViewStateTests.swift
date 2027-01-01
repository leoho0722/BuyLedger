//
//  InsightsViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `InsightsViewState` 的單元測試，涵蓋共用狀態的對映與讀不懂的數值
@MainActor
struct InsightsViewStateTests {

    // MARK: - Properties

    /// 分析頁統計內容的建立方式
    private let support = InsightsTestSupport()

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "分析頁", record: { faults.append($0) })
    }

    // spectra-scenario: honest-state-feedback / Insights surfaces an order load failure
    // spectra-scenario: analytics-trend-comparison / No figures are shown before the first computation has finished
    /// 驗證四種讀取結果各對映成一種畫面，讀取中與失敗時沒有數字，也不顯示空狀態
    ///
    /// - Parameter scenario: 讀取結果與預期畫面
    @Test(
        "讀取中、失敗、沒有訂單與有統計各顯示對應的畫面",
        arguments: ContentScenario.allCases
    )
    func init_各種讀取結果_對映成對應畫面(scenario: ContentScenario) {
        // Given
        let state = SharedPresentation.insights.InsightsState(
            selectedRange: .TWELVE_MONTHS,
            content: makeContent(for: scenario)
        )

        // When
        let viewState = InsightsViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(viewState.content == scenario.expectedContent)
    }

    /// 驗證三種期間由共用狀態讀入與送給共用 Store 時各對映成同一個期間
    @Test("三種期間在讀入與送出時各對映成同一個期間")
    func init_三種期間_讀入與送出一致() {
        // Given
        let ranges: [(SharedPresentation.insights.InsightsRange, InsightsDateRange)] = [
            (.THIRTY_DAYS, .thirtyDays),
            (.SIX_MONTHS, .sixMonths),
            (.TWELVE_MONTHS, .twelveMonths),
        ]

        for (shared, expected) in ranges {
            // When
            let viewState = InsightsViewState(
                SharedPresentation.insights.InsightsState(
                    selectedRange: shared,
                    content: SharedPresentation.insights.InsightsContent.Loading.shared
                ),
                reader: .failingOnUnreadable
            )

            // Then
            #expect(viewState.selectedRange == expected)
            #expect(expected.sharedRange == shared)
        }
        #expect(ranges.map(\.1) == InsightsDateRange.allCases)
    }

    /// 驗證剛切換期間、新的統計還沒算完時，選擇器是新的期間，統計仍標示它計算時的期間
    ///
    /// - Throws: 狀態沒有統計時由 `#require` 丟出
    @Test("切換期間後還沒算完時，統計保留自己的期間")
    func init_切換期間還沒算完_選擇器與統計的期間各自對映() throws {
        // Given
        let state = SharedPresentation.insights.InsightsState(
            selectedRange: .THIRTY_DAYS,
            content: support.makeSharedAnalytics(range: .TWELVE_MONTHS)
        )

        // When
        let viewState = InsightsViewState(state, reader: .failingOnUnreadable)

        // Then
        let analytics = try #require(analytics(of: viewState))
        #expect(viewState.selectedRange == .thirtyDays)
        #expect(analytics.range == .twelveMonths)
    }

    /// 驗證統計的每個欄位都對映到畫面值，金額由字串轉成 `Decimal`，熱力圖的格子以座標取用
    ///
    /// - Throws: 狀態沒有統計時由 `#require` 丟出
    @Test("統計的金額、比例、排行與熱力圖逐一對映")
    func init_分析統計_欄位逐一對映() throws {
        // Given
        let state = SharedPresentation.insights.InsightsState(
            selectedRange: .SIX_MONTHS,
            content: makeSharedAnalytics()
        )

        // When
        let viewState = InsightsViewState(state, reader: .failingOnUnreadable)

        // Then
        let analytics = try #require(analytics(of: viewState))
        #expect(analytics.range == .sixMonths)
        #expect(
            analytics.trend == [
                InsightsTrendBucket(label: "2026/03", profit: Decimal(literal: "-120.5")),
                InsightsTrendBucket(label: "2026/04", profit: Decimal(literal: "830.25")),
            ]
        )
        #expect(analytics.totalProfit == Decimal(literal: "709.75"))
        #expect(analytics.profitChange == .ratio(Decimal(literal: "-0.6666666667")))
        #expect(
            analytics.categories == [
                InsightsCategory(name: "美妝", profit: Decimal(literal: "500.5"), ratio: 1),
                InsightsCategory(name: "服飾", profit: Decimal(literal: "125.125"), ratio: 0.25),
            ]
        )
        #expect(
            analytics.costSegments == [
                InsightsCostSegment(
                    kind: .itemCost,
                    title: .catalog("orders.detail.label.itemCost"),
                    value: Decimal(literal: "812.5"),
                    tone: .accent
                ),
            ]
        )
        #expect(analytics.totalCost == Decimal(literal: "812.5"))
        #expect(
            analytics.campaignRanks == [
                CampaignProfitRank(
                    id: "campaign-1",
                    rank: 1,
                    campaignName: "春季團",
                    profit: Decimal(literal: "300.75"),
                    ratio: 1
                ),
            ]
        )
        #expect(
            analytics.heatmap == InsightsHeatmap(
                cells: [
                    InsightsHeatmap.Key(week: 0, weekday: 6): 1,
                    InsightsHeatmap.Key(week: 7, weekday: 0): 3,
                ],
                maxCount: 3
            )
        )
    }

    /// 驗證每一種數值字串格式錯誤時都沒有數值而不是 0，並各記一筆只有欄位名稱的紀錄
    ///
    /// - Throws: 狀態沒有統計時由 `#require` 丟出
    @Test("數值格式錯誤時沒有數值，紀錄只寫欄位名稱")
    func init_數值格式錯誤_沒有數值並只記欄位名稱() throws {
        // Given
        let state = SharedPresentation.insights.InsightsState(
            selectedRange: .TWELVE_MONTHS,
            content: makeUnreadableAnalytics(amount: "1,5")
        )

        // When
        let viewState = InsightsViewState(state, reader: reader)

        // Then
        let analytics = try #require(analytics(of: viewState))
        #expect(analytics.trend.map(\.profit) == [nil])
        #expect(analytics.totalProfit == nil)
        #expect(analytics.profitChange == .unreadable)
        #expect(analytics.categories.map(\.profit) == [nil])
        #expect(analytics.costSegments.map(\.value) == [nil])
        #expect(analytics.totalCost == nil)
        #expect(analytics.campaignRanks.map(\.profit) == [nil])
        #expect(
            faults.events.sorted() == [
                "分析頁的欄位讀不懂：campaignRanks.profit",
                "分析頁的欄位讀不懂：categories.profit",
                "分析頁的欄位讀不懂：costSegments.amount",
                "分析頁的欄位讀不懂：profitChange",
                "分析頁的欄位讀不懂：totalCost",
                "分析頁的欄位讀不懂：totalProfit",
                "分析頁的欄位讀不懂：trend.profit",
            ]
        )
    }

    /// 驗證沒有比較值是正常情況，不當成讀不懂，也不留下紀錄
    ///
    /// - Throws: 狀態沒有統計時由 `#require` 丟出
    @Test("沒有比較值時不留下紀錄")
    func init_沒有比較值_不當成讀不懂() throws {
        // Given
        let state = SharedPresentation.insights.InsightsState(
            selectedRange: .TWELVE_MONTHS,
            content: support.makeSharedAnalytics(profitChange: nil)
        )

        // When
        let viewState = InsightsViewState(state, reader: reader)

        // Then
        let analytics = try #require(analytics(of: viewState))
        #expect(analytics.profitChange == .noComparison)
        #expect(faults.events == [])
    }
}

// MARK: - Nested Types

extension InsightsViewStateTests {

    /// 一種讀取結果與預期畫面
    enum ContentScenario: CaseIterable, Sendable {

        /// 還沒有讀到訂單，或第一次的統計還沒算完
        case loading

        /// 第一次讀取就失敗
        case failed

        /// 讀完沒有任何訂單
        case noOrders

        /// 有訂單而且已經算完
        case analytics
    }
}

private extension InsightsViewStateTests.ContentScenario {

    /// 預期顯示的畫面
    var expectedContent: InsightsViewState.Content {
        switch self {
        case .loading:
            .loading

        case .failed:
            .failed("orders.general.message.ordersLoadFailed")

        case .noOrders:
            .empty

        case .analytics:
            .analytics(InsightsTestSupport().makeAnalytics())
        }
    }
}

// MARK: - Private Method

private extension InsightsViewStateTests {

    /// 建立情境對應的共用模組內容
    ///
    /// - Parameter scenario: 讀取結果
    /// - Returns: 共用模組的分析頁內容
    func makeContent(
        for scenario: ContentScenario
    ) -> any SharedPresentation.insights.InsightsContent {
        switch scenario {
        case .loading:
            SharedPresentation.insights.InsightsContent.Loading.shared

        case .failed:
            SharedPresentation.insights.InsightsContent.Failed.shared

        case .noOrders:
            SharedPresentation.insights.InsightsContent.Empty.shared

        case .analytics:
            support.makeSharedAnalytics()
        }
    }

    /// 取出畫面值的統計
    ///
    /// - Parameter viewState: 分析頁的畫面值
    /// - Returns: 統計；畫面顯示其他內容時為 `nil`
    func analytics(of viewState: InsightsViewState) -> InsightsAnalytics? {
        guard case .analytics(let analytics) = viewState.content else {
            return nil
        }
        return analytics
    }

    /// 建立每個欄位都有不同內容的共用模組統計
    ///
    /// - Returns: 過去 6 個月的統計
    func makeSharedAnalytics() -> SharedPresentation.insights.InsightsContent.Analytics {
        support.makeSharedAnalytics(
            range: .SIX_MONTHS,
            trend: [
                SharedPresentation.insights.InsightsTrendItem(label: "2026/03", profit: "-120.5"),
                SharedPresentation.insights.InsightsTrendItem(label: "2026/04", profit: "830.25"),
            ],
            totalProfit: "709.75",
            profitChange: "-0.6666666667",
            categories: [
                SharedPresentation.insights.InsightsCategoryItem(
                    name: "美妝",
                    profit: "500.5",
                    ratio: 1
                ),
                SharedPresentation.insights.InsightsCategoryItem(
                    name: "服飾",
                    profit: "125.125",
                    ratio: 0.25
                ),
            ],
            costSegments: [
                SharedPresentation.insights.InsightsCostItem(
                    kind: SharedPresentation.insights.InsightsCostKind.ItemCost.shared,
                    amount: "812.5"
                ),
            ],
            totalCost: "812.5",
            campaignRanks: [
                SharedPresentation.insights.InsightsCampaignRankItem(
                    id: "campaign-1",
                    rank: 1,
                    campaignName: "春季團",
                    profit: "300.75",
                    ratio: 1
                ),
            ],
            heatmap: SharedPresentation.insights.InsightsOrderHeatmap(
                cells: [
                    SharedPresentation.insights.InsightsHeatmapCell(
                        week: 0,
                        weekday: 6,
                        orderCount: 1
                    ),
                    SharedPresentation.insights.InsightsHeatmapCell(
                        week: 7,
                        weekday: 0,
                        orderCount: 3
                    ),
                ],
                maxCount: 3
            )
        )
    }

    /// 建立每個數值欄位都是同一個字串的共用模組統計
    ///
    /// - Parameter amount: 填入每個數值欄位的字串
    /// - Returns: 各種資料各一筆的統計
    func makeUnreadableAnalytics(
        amount: String
    ) -> SharedPresentation.insights.InsightsContent.Analytics {
        support.makeSharedAnalytics(
            trend: [
                SharedPresentation.insights.InsightsTrendItem(label: "26/04", profit: amount),
            ],
            totalProfit: amount,
            profitChange: amount,
            categories: [
                SharedPresentation.insights.InsightsCategoryItem(
                    name: "美妝",
                    profit: amount,
                    ratio: 1
                ),
            ],
            costSegments: [
                SharedPresentation.insights.InsightsCostItem(
                    kind: SharedPresentation.insights.InsightsCostKind.ItemCost.shared,
                    amount: amount
                ),
            ],
            totalCost: amount,
            campaignRanks: [
                SharedPresentation.insights.InsightsCampaignRankItem(
                    id: "campaign-1",
                    rank: 1,
                    campaignName: "春季團",
                    profit: amount,
                    ratio: 1
                ),
            ]
        )
    }
}
