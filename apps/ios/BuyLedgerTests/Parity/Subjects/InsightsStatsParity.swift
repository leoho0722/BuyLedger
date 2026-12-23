//
//  InsightsStatsParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

@testable import BuyLedger

/// 分析頁的走勢、類別、成本結構、下單熱力圖與開團毛利排行
struct InsightsStatsParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "insights-stats"

    /// 台北時區的 IANA 名稱
    private let taipei = "Asia/Taipei"

    /// 洛杉磯時區的 IANA 名稱，有日光節約時間
    private let losAngeles = "America/Los_Angeles"
}

// MARK: - Nested Types

extension InsightsStatsParity {

    /// 案例輸入
    struct Input: Codable, ParityDatedInputProtocol {

        /// 全部開團
        var campaigns: [ParityCampaign] = []

        /// 每週的第一天
        var firstWeekday = 1

        /// 當作現在的時間
        var nowEpochMillis: EpochMilliseconds

        /// 全部訂單
        var orders: [ParityOrder]

        /// 趨勢期間的 raw value
        var range = InsightsDateRange.thirtyDays.rawValue

        /// 時區的 IANA 名稱
        var timeZone: String
    }

    /// 案例結果
    struct Expected: Codable {

        /// 開團毛利排行，由高到低
        var campaignRanking: [CampaignRank]

        /// 類別獲利排行，由高到低，獲利相同時依名稱
        var categories: [Category]

        /// 成本結構，依畫面的排列順序
        var costSegments: [CostSegment]

        /// 下單熱力圖
        var heatmap: Heatmap

        /// 全部期間的總成本
        var totalCost: CanonicalDecimal

        /// 期間內的獲利
        var totalProfit: CanonicalDecimal

        /// 走勢圖的每一段，由舊到新
        var trendBuckets: [TrendBucket]

        /// 獲利相對上一個等長期間的成長率
        @ExplicitNull var trendRatio: CanonicalDecimal?
    }

    /// 開團毛利排行的一列
    struct CampaignRank: Codable {

        /// 開團名稱
        var campaignName: String

        /// 開團識別碼
        var id: String

        /// 毛利
        var profit: CanonicalDecimal

        /// 名次，由 1 起算
        var rank: Int

        /// 相對於第一名的比例，只用於進度條長度
        var ratio: Double
    }

    /// 類別獲利排行的一列
    struct Category: Codable {

        /// 類別名稱，已去頭尾空白
        var name: String

        /// 累計獲利
        var profit: CanonicalDecimal

        /// 相對於第一名的比例，只用於進度條長度
        var ratio: Double
    }

    /// 成本結構的一個區塊
    struct CostSegment: Codable {

        /// 金額
        var amount: CanonicalDecimal

        /// 區塊的識別字串
        var id: String
    }

    /// 下單熱力圖
    struct Heatmap: Codable {

        /// 有訂單的格子，依週次與星期排列
        var cells: [HeatmapCell]

        /// 單日最高筆數；沒有訂單時為 1
        var maxCount: Int
    }

    /// 下單熱力圖的一格
    struct HeatmapCell: Codable {

        /// 訂單筆數
        var count: Int

        /// 第幾週，0 為最早、7 為本週
        var week: Int

        /// 星期幾，0 為週一、6 為週日
        var weekday: Int
    }

    /// 走勢圖的一段
    struct TrendBucket: Codable {

        /// 期間的標籤
        var label: String

        /// 期間內的獲利
        var profit: CanonicalDecimal
    }
}

// MARK: - ParitySubjectProtocol

extension InsightsStatsParity: ParitySubjectProtocol {

    /// 走勢、類別、成本結構、熱力圖與開團排行的案例
    var cases: [ParityCase<Input>] {
        trendCases + trendRatioCases + categoryCases + costCases + heatmapCases + campaignCases
    }

    /// 計算分析頁統計
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 分析頁統計
    /// - Throws: 時區名稱或趨勢期間不存在時拋出錯誤
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        guard let range = InsightsDateRange(rawValue: input.range) else {
            throw .invalidInput(reason: "找不到趨勢期間「\(input.range)」")
        }
        let calendar = try input.makeCalendar()
        let now = input.nowEpochMillis.date
        let orders = input.orders.map(\.ledgerOrder)
        let stats = InsightsStats(
            orders: orders,
            range: range,
            referenceDate: now,
            calendar: calendar
        )
        let ranking = InsightsStats.campaignProfitRanking(
            campaigns: input.campaigns.map(\.campaign),
            orders: orders
        )
        return Expected(
            campaignRanking: ranking.map {
                CampaignRank(
                    campaignName: $0.campaignName,
                    id: $0.id,
                    profit: CanonicalDecimal($0.profit),
                    rank: $0.rank,
                    ratio: $0.ratio
                )
            },
            categories: stats.categories.map {
                Category(name: $0.name, profit: CanonicalDecimal($0.profit), ratio: $0.ratio)
            },
            costSegments: stats.costSegments.map {
                CostSegment(amount: CanonicalDecimal($0.value), id: $0.kind.identifier)
            },
            heatmap: makeHeatmap(
                InsightsHeatmap.make(orders: orders, referenceDate: now, calendar: calendar)
            ),
            totalCost: CanonicalDecimal(stats.totalCost),
            totalProfit: CanonicalDecimal(stats.totalProfit),
            trendBuckets: stats.trendBuckets.map {
                TrendBucket(label: $0.label, profit: CanonicalDecimal($0.profit))
            },
            trendRatio: stats.trendRatio.map(CanonicalDecimal.init)
        )
    }
}

// MARK: - Private Method

private extension InsightsStatsParity {

    /// 三種期間的起訖邊界，含日光節約切換與從 31 日往回推整月
    var trendCases: [ParityCase<Input>] {
        [
            april("no orders", []),
            ParityCase(
                name: "thirty days across the start of daylight saving time",
                input: Input(
                    nowEpochMillis: "2026-03-20T12:00:00.000-07:00",
                    orders: [
                        order("prior start", at: "2026-01-19T12:00:00.000-08:00", charged: 1),
                        order("before prior", at: "2026-01-19T11:59:59.999-08:00", charged: 2),
                        order("prior end", at: "2026-02-18T11:59:59.999-08:00", charged: 4),
                        order("between periods", at: "2026-02-18T12:00:00.000-08:00", charged: 8),
                        order("first day", at: "2026-02-19T00:00:00.000-08:00", charged: 16),
                        order("day of change", at: "2026-03-08T00:00:00.000-08:00", charged: 32),
                        order("after change", at: "2026-03-08T23:59:59.999-07:00", charged: 64),
                        order("next day", at: "2026-03-09T00:00:00.000-07:00", charged: 128),
                        order("today", at: "2026-03-20T23:59:59.999-07:00", charged: 256),
                        order("tomorrow", at: "2026-03-21T00:00:00.000-07:00", charged: 512),
                    ],
                    timeZone: losAngeles
                )
            ),
            ParityCase(
                name: "thirty days across the end of daylight saving time",
                input: Input(
                    nowEpochMillis: "2026-11-10T12:00:00.000-08:00",
                    orders: [
                        order("prior", at: "2026-10-11T11:59:59.999-07:00", charged: 3),
                        order("first day", at: "2026-10-12T00:00:00.000-07:00", charged: 1),
                        order("repeated hour a", at: "2026-11-01T01:30:00.000-07:00", charged: 2),
                        order("repeated hour b", at: "2026-11-01T01:30:00.000-08:00", charged: 4),
                        order("end of day", at: "2026-11-01T23:59:59.999-08:00", charged: 8),
                        order("next day", at: "2026-11-02T00:00:00.000-08:00", charged: 16),
                    ],
                    timeZone: losAngeles
                )
            ),
            ParityCase(
                name: "six months stepping back from the last day of March",
                input: Input(
                    nowEpochMillis: "2026-03-31T12:00:00.000+08:00",
                    orders: sixMonthOrders,
                    range: InsightsDateRange.sixMonths.rawValue,
                    timeZone: taipei
                )
            ),
            ParityCase(
                name: "twelve months stepping back from the last day of March",
                input: Input(
                    nowEpochMillis: "2026-03-31T12:00:00.000-07:00",
                    orders: [
                        order("prior", at: "2025-03-31T11:59:59.999-07:00", charged: 7),
                        order("between periods", at: "2025-03-31T12:00:00.000-07:00", charged: 1),
                        order("april", at: "2025-04-01T00:00:00.000-07:00", charged: 2),
                        order("november", at: "2025-11-30T23:59:59.999-08:00", charged: 4),
                        order("february", at: "2026-02-28T23:59:59.999-08:00", charged: 8),
                        order("march", at: "2026-03-01T00:00:00.000-08:00", charged: 16),
                    ],
                    range: InsightsDateRange.twelveMonths.rawValue,
                    timeZone: losAngeles
                )
            ),
        ]
    }

    /// 半年期間的訂單，上一期由 2025 年 9 月 30 日再往回推半年
    var sixMonthOrders: [ParityOrder] {
        [
            order("before prior", at: "2025-03-30T11:59:59.999+08:00", charged: 1),
            order("prior start", at: "2025-03-30T12:00:00.000+08:00", charged: 2),
            order("prior end", at: "2025-09-30T11:59:59.999+08:00", charged: 4),
            order("between periods", at: "2025-09-30T12:00:00.000+08:00", charged: 8),
            order("october", at: "2025-10-01T00:00:00.000+08:00", charged: 16),
            order("november", at: "2025-11-30T23:59:59.999+08:00", charged: 32),
            order("february", at: "2026-02-28T23:59:59.999+08:00", charged: 64),
            order("march", at: "2026-03-01T00:00:00.000+08:00", charged: 128),
        ]
    }

    /// 與上一期比較的邊界
    var trendRatioCases: [ParityCase<Input>] {
        [
            april(
                "trend ratio that does not terminate",
                [
                    order("prior", at: "2026-03-01T12:00:00.000+08:00", charged: 300),
                    order("current", at: "2026-04-10T12:00:00.000+08:00", charged: 1_000),
                ]
            ),
            april(
                "previous period at a loss",
                [
                    order(
                        "prior",
                        at: "2026-03-01T12:00:00.000+08:00",
                        charged: 100,
                        cost: 400
                    ),
                    order("current", at: "2026-04-10T12:00:00.000+08:00", charged: 100),
                ]
            ),
            april(
                "previous period whose profits cancel out",
                [
                    order(
                        "gain",
                        at: "2026-03-01T12:00:00.000+08:00",
                        charged: 400,
                        cost: 100
                    ),
                    order(
                        "loss",
                        at: "2026-03-02T12:00:00.000+08:00",
                        charged: 100,
                        cost: 400
                    ),
                    order("current", at: "2026-04-10T12:00:00.000+08:00", charged: 100),
                ]
            ),
        ]
    }

    /// 類別的同分排序、去空白、合併訂單的歸屬與虧損類別
    var categoryCases: [ParityCase<Input>] {
        [
            april(
                "categories with equal profits follow the name",
                [
                    categorized("a", ["Item 10"], charged: 500),
                    categorized("b", ["Item 2"], charged: 500),
                    categorized("c", ["Tea"], charged: 900),
                ]
            ),
            april(
                "category names are trimmed and blank names are skipped",
                [
                    categorized("a", [" Tea ", "   "], charged: 500),
                    categorized("b", ["Tea", "Cup"], charged: 300),
                    categorized("c", [], charged: 200),
                ]
            ),
            april(
                "merged sources keep their categories",
                [
                    categorized(
                        "a",
                        ["Tea"],
                        charged: 1_000,
                        status: .merged
                    ),
                    categorized(
                        "b",
                        ["Cup"],
                        charged: 2_000,
                        status: .merged
                    ),
                    ParityOrder(
                        id: "m",
                        chargedAmount: 3_000,
                        categories: ["Tea", "Cup"],
                        mergedSourceIDs: ["a", "b"]
                    ),
                ]
            ),
            april(
                "category at a loss has no ratio",
                [
                    categorized("a", ["Tea"], charged: 300),
                    categorized(
                        "b",
                        ["Cup"],
                        charged: 100,
                        cost: 400
                    ),
                ]
            ),
            april(
                "every category at a loss",
                [
                    categorized(
                        "a",
                        ["Tea"],
                        charged: 100,
                        cost: 200
                    ),
                    categorized(
                        "b",
                        ["Cup"],
                        charged: 100,
                        cost: 400
                    ),
                ]
            ),
        ]
    }

    /// 成本結構的固定區塊與費用排序
    var costCases: [ParityCase<Input>] {
        [
            april(
                "cost segments skip zero amounts and list fees by name",
                [
                    ParityOrder(
                        id: "a",
                        itemCost: "812.5",
                        internationalShipping: 150,
                        chargedAmount: 1_290,
                        feeEntries: [
                            ParityFeeEntry(name: "Fee 10", value: "0.0367"),
                            ParityFeeEntry(name: "Fee 2", calculation: .fixedAmount, value: 15),
                            ParityFeeEntry(name: "Free", value: 0),
                        ]
                    ),
                    ParityOrder(
                        id: "b",
                        itemCost: 300,
                        foreignDomesticShipping: "45.25",
                        chargedAmount: 500,
                        feeEntries: [ParityFeeEntry(name: "Fee 10", value: "0.02")]
                    ),
                    ParityOrder(
                        id: "c",
                        status: .cancelled,
                        itemCost: 999,
                        domesticShipping: 60,
                        chargedAmount: 999
                    ),
                ]
            ),
        ]
    }

    /// 熱力圖的週界，含只差每週起點的兩個案例與日光節約切換
    var heatmapCases: [ParityCase<Input>] {
        let orders = [
            order("nine weeks", at: "2026-02-22T23:59:59.999+08:00", charged: 0),
            order("eight weeks", at: "2026-02-23T00:00:00.000+08:00", charged: 0),
            order("last sunday", at: "2026-04-12T23:59:59.999+08:00", charged: 0),
            order("monday", at: "2026-04-13T00:00:00.000+08:00", charged: 0),
            order("monday again", at: "2026-04-13T12:00:00.000+08:00", charged: 0),
            order("sunday", at: "2026-04-19T12:00:00.000+08:00", charged: 0),
            order("next monday", at: "2026-04-20T00:00:00.000+08:00", charged: 0),
        ]
        let weekStarts = [(label: "Sunday", weekday: 1), (label: "Monday", weekday: 2)]
        return weekStarts.map { weekStart in
            ParityCase(
                name: "heatmap when the calendar week starts on \(weekStart.label)",
                input: Input(
                    firstWeekday: weekStart.weekday,
                    nowEpochMillis: "2026-04-19T12:00:00.000+08:00",
                    orders: orders,
                    timeZone: taipei
                )
            )
        }
    }

    /// 開團毛利排行，略過沒有訂單的開團
    var campaignCases: [ParityCase<Input>] {
        [
            april(
                "campaigns ranked by profit",
                [
                    inCampaign("a", "Spring", charged: 500),
                    inCampaign(
                        "b",
                        "Summer",
                        charged: 1_290,
                        cost: 90
                    ),
                    inCampaign(
                        "c",
                        "Autumn",
                        charged: 100,
                        cost: 400
                    ),
                ],
                campaigns: [
                    ParityCampaign(id: "1", name: "Spring"),
                    ParityCampaign(id: "2", name: "Summer"),
                    ParityCampaign(id: "3", name: "Autumn"),
                    ParityCampaign(id: "4", name: "Winter"),
                ]
            ),
            april(
                "campaigns with equal profits follow the name",
                [
                    inCampaign("a", "Item 10", charged: 500),
                    inCampaign("b", "Item 2", charged: 500),
                    inCampaign("c", "Tea", charged: 900),
                ],
                campaigns: [
                    ParityCampaign(id: "1", name: "Item 10"),
                    ParityCampaign(id: "2", name: "Item 2"),
                    ParityCampaign(id: "3", name: "Tea"),
                ]
            ),
            april(
                "campaigns with the same name follow the identifier",
                [inCampaign("a", "Spring", charged: 500)],
                campaigns: [
                    ParityCampaign(id: "2", name: "Spring"),
                    ParityCampaign(id: "1", name: "Spring"),
                ]
            ),
            april(
                "every campaign at a loss",
                [
                    inCampaign(
                        "a",
                        "Spring",
                        charged: 100,
                        cost: 150
                    ),
                    inCampaign(
                        "b",
                        "Summer",
                        charged: 100,
                        cost: 400
                    ),
                ],
                campaigns: [
                    ParityCampaign(id: "1", name: "Summer"),
                    ParityCampaign(id: "2", name: "Spring"),
                ]
            ),
        ]
    }

    /// 建立現在為台北時間 4 月 15 日中午、期間為 30 天的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - orders: 全部訂單
    ///   - campaigns: 全部開團
    /// - Returns: 案例
    func april(
        _ name: String,
        _ orders: [ParityOrder],
        campaigns: [ParityCampaign] = []
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                campaigns: campaigns,
                nowEpochMillis: "2026-04-15T12:00:00.000+08:00",
                orders: orders,
                timeZone: taipei
            )
        )
    }

    /// 建立只有收款與商品成本的訂單
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - date: 訂單日期
    ///   - charged: 收款金額
    ///   - cost: 商品成本
    /// - Returns: 訂單
    func order(
        _ id: String,
        at date: EpochMilliseconds,
        charged: CanonicalDecimal,
        cost: CanonicalDecimal = 0
    ) -> ParityOrder {
        ParityOrder(
            id: id,
            dateEpochMillis: date,
            itemCost: cost,
            chargedAmount: charged
        )
    }

    /// 建立有商品類別的訂單
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - categories: 商品類別
    ///   - charged: 收款金額
    ///   - cost: 商品成本
    ///   - status: 訂單狀態
    /// - Returns: 訂單
    func categorized(
        _ id: String,
        _ categories: [String],
        charged: CanonicalDecimal,
        cost: CanonicalDecimal = 0,
        status: OrderStatus = .confirmed
    ) -> ParityOrder {
        ParityOrder(
            id: id,
            status: status,
            itemCost: cost,
            chargedAmount: charged,
            categories: categories
        )
    }

    /// 建立屬於一個開團的訂單
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - campaignName: 開團名稱
    ///   - charged: 收款金額
    ///   - cost: 商品成本
    /// - Returns: 訂單
    func inCampaign(
        _ id: String,
        _ campaignName: String,
        charged: CanonicalDecimal,
        cost: CanonicalDecimal = 0
    ) -> ParityOrder {
        ParityOrder(
            id: id,
            itemCost: cost,
            chargedAmount: charged,
            campaignNames: [campaignName]
        )
    }

    /// 把熱力圖轉成依週次與星期排列的格子
    ///
    /// - Parameter heatmap: 熱力圖
    /// - Returns: 寫進對照檔的熱力圖
    func makeHeatmap(_ heatmap: InsightsHeatmap) -> Heatmap {
        Heatmap(
            cells: heatmap.cells
                .map { HeatmapCell(count: $0.value, week: $0.key.week, weekday: $0.key.weekday) }
                .sorted { ($0.week, $0.weekday) < ($1.week, $1.weekday) },
            maxCount: heatmap.maxCount
        )
    }
}
