//
//  DashboardStatsParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

@testable import BuyLedger

/// 總覽頁的本月統計、與上月的比較、月目標與近期訂單
struct DashboardStatsParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "dashboard-stats"

    /// 台北時區的 IANA 名稱
    private let taipei = "Asia/Taipei"

    /// 洛杉磯時區的 IANA 名稱，有日光節約時間
    private let losAngeles = "America/Los_Angeles"
}

// MARK: - Nested Types

extension DashboardStatsParity {

    /// 案例輸入
    struct Input: Codable, ParityDatedInputProtocol {

        /// 每週的第一天
        var firstWeekday = 1

        /// 月目標金額；0 表示未設定
        var monthlyGoal: CanonicalDecimal = 0

        /// 當作現在的時間
        var nowEpochMillis: EpochMilliseconds

        /// 全部訂單
        var orders: [ParityOrder]

        /// 時區的 IANA 名稱
        var timeZone: String
    }

    /// 案例結果
    struct Expected: Codable {

        /// 進行中的訂單筆數
        var activeCount: Int

        /// 本月成本
        var cost: CanonicalDecimal

        /// 成本相對上月的成長率
        @ExplicitNull var costDelta: CanonicalDecimal?

        /// 月目標的整數百分比
        var goalPercent: Int

        /// 月目標的進度，只用於進度條長度
        var goalProgress: Double

        /// 本月毛利率
        var margin: CanonicalDecimal

        /// 毛利率相對上月的差
        @ExplicitNull var marginDelta: CanonicalDecimal?

        /// 本月計入營收的訂單筆數
        var orderCount: Int

        /// 本月獲利
        var profit: CanonicalDecimal

        /// 獲利相對上月的成長率
        @ExplicitNull var profitDelta: CanonicalDecimal?

        /// 近期訂單的編號，依畫面的排列順序
        var recentOrderIDs: [String]

        /// 本月營收
        var revenue: CanonicalDecimal

        /// 營收相對上月的成長率
        @ExplicitNull var revenueDelta: CanonicalDecimal?

        /// 近 12 個月的獲利，由舊到新，只用於走勢圖
        var sparkline: [Double]
    }

    /// 月初前後的同一個當地時刻，在兩個時區各自的時間點
    private struct MonthStartInstant {

        /// 案例名稱內的說明
        let label: String

        /// 台北時間的時間點
        let taipei: EpochMilliseconds

        /// 洛杉磯時間的時間點
        let losAngeles: EpochMilliseconds
    }
}

// MARK: - ParitySubjectProtocol

extension DashboardStatsParity: ParitySubjectProtocol {

    /// 月份邊界、與上月的比較、月目標與近期訂單的案例
    var cases: [ParityCase<Input>] {
        monthStartCases + comparisonCases + goalCases + orderListCases
    }

    /// 計算總覽頁統計
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 總覽頁統計
    /// - Throws: 時區名稱不存在時拋出錯誤
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        let stats = DashboardStats(
            orders: input.orders.map(\.ledgerOrder),
            monthlyGoal: input.monthlyGoal.value,
            referenceDate: input.nowEpochMillis.date,
            calendar: try input.makeCalendar()
        )
        return Expected(
            activeCount: stats.activeCount,
            cost: CanonicalDecimal(stats.cost),
            costDelta: stats.costDelta.map(CanonicalDecimal.init),
            goalPercent: stats.goalPercent,
            goalProgress: Double(stats.goalProgress),
            margin: CanonicalDecimal(stats.margin),
            marginDelta: stats.marginDelta.map(CanonicalDecimal.init),
            orderCount: stats.orderCount,
            profit: CanonicalDecimal(stats.profit),
            profitDelta: stats.profitDelta.map(CanonicalDecimal.init),
            recentOrderIDs: stats.recentOrders.map(\.id),
            revenue: CanonicalDecimal(stats.revenue),
            revenueDelta: stats.revenueDelta.map(CanonicalDecimal.init),
            sparkline: stats.sparkline
        )
    }
}

// MARK: - Private Method

private extension DashboardStatsParity {

    /// 月初 00:00 前後一毫秒的訂單，在兩個時區各自歸到哪個月
    var monthStartCases: [ParityCase<Input>] {
        let instants = [
            MonthStartInstant(
                label: "one millisecond before the month starts",
                taipei: "2026-03-31T23:59:59.999+08:00",
                losAngeles: "2026-03-31T23:59:59.999-07:00"
            ),
            MonthStartInstant(
                label: "at the start of the month",
                taipei: "2026-04-01T00:00:00.000+08:00",
                losAngeles: "2026-04-01T00:00:00.000-07:00"
            ),
            MonthStartInstant(
                label: "one millisecond after the month starts",
                taipei: "2026-04-01T00:00:00.001+08:00",
                losAngeles: "2026-04-01T00:00:00.001-07:00"
            ),
        ]
        return instants.flatMap { instant in
            [
                ParityCase(
                    name: "\(instant.label) in Taipei",
                    input: Input(
                        nowEpochMillis: "2026-04-15T12:00:00.000+08:00",
                        orders: [
                            order(
                                "a",
                                at: instant.taipei,
                                charged: 1_000,
                                cost: 700
                            ),
                        ],
                        timeZone: taipei
                    )
                ),
                ParityCase(
                    name: "\(instant.label) in Los Angeles",
                    input: Input(
                        nowEpochMillis: "2026-04-15T12:00:00.000-07:00",
                        orders: [
                            order(
                                "a",
                                at: instant.losAngeles,
                                charged: 1_000,
                                cost: 700
                            ),
                        ],
                        timeZone: losAngeles
                    )
                ),
            ]
        }
    }

    /// 從 31 日往回推整月，以及與上月比較的邊界
    var comparisonCases: [ParityCase<Input>] {
        [
            april("no orders", []),
            ParityCase(
                name: "stepping back whole months from the last day of March",
                input: Input(
                    nowEpochMillis: "2026-03-31T12:00:00.000+08:00",
                    orders: [
                        order("a", at: "2025-04-01T00:00:00.000+08:00", charged: 1),
                        order("b", at: "2025-06-30T23:59:59.999+08:00", charged: 2),
                        order("c", at: "2025-09-30T12:00:00.000+08:00", charged: 4),
                        order("d", at: "2025-11-30T12:00:00.000+08:00", charged: 8),
                        order("e", at: "2026-02-28T23:59:59.999+08:00", charged: 16),
                        order("f", at: "2026-03-01T00:00:00.000+08:00", charged: 32),
                        order("g", at: "2025-03-31T23:59:59.999+08:00", charged: 64),
                    ],
                    timeZone: taipei
                )
            ),
            april(
                "previous month with zero revenue",
                [
                    order(
                        "a",
                        at: "2026-03-10T12:00:00.000+08:00",
                        charged: 0,
                        cost: 100
                    ),
                    order(
                        "b",
                        at: "2026-04-10T12:00:00.000+08:00",
                        charged: 1_290,
                        cost: 1_153
                    ),
                ]
            ),
            april(
                "growth ratios that do not terminate",
                [
                    order(
                        "a",
                        at: "2026-03-10T12:00:00.000+08:00",
                        charged: 900,
                        cost: 600
                    ),
                    order(
                        "b",
                        at: "2026-04-10T12:00:00.000+08:00",
                        charged: 1_000,
                        cost: 1_100
                    ),
                ]
            ),
            april(
                "previous month at a loss",
                [
                    order(
                        "a",
                        at: "2026-03-10T12:00:00.000+08:00",
                        charged: 100,
                        cost: 400
                    ),
                    order(
                        "b",
                        at: "2026-04-10T12:00:00.000+08:00",
                        charged: 500,
                        cost: 400
                    ),
                ]
            ),
        ]
    }

    /// 月目標的百分比，含剛好整除、差一點達標、虧損與超過目標
    var goalCases: [ParityCase<Input>] {
        let goals: [(name: String, charged: CanonicalDecimal, goal: CanonicalDecimal)] = [
            ("goal reached by exactly 29 percent", 2_900, 10_000),
            ("goal reached by exactly 7 percent", 700, 10_000),
            ("goal missed by one dollar", 999, 1_000),
            ("goal percentage that does not terminate", 1_000, 3_000),
            ("goal reached exactly", 1_000, 1_000),
            ("goal exceeded", 1_290, 1_000),
        ]
        return goals.map { goal in
            april(
                goal.name,
                [order("a", at: "2026-04-10T12:00:00.000+08:00", charged: goal.charged)],
                goal: goal.goal
            )
        } + [
            april(
                "loss against a goal",
                [
                    order(
                        "a",
                        at: "2026-04-10T12:00:00.000+08:00",
                        charged: 100,
                        cost: 400
                    ),
                ],
                goal: 1_000
            ),
        ]
    }

    /// 近期訂單的排列、每種狀態的計數與合併訂單的歸屬
    var orderListCases: [ParityCase<Input>] {
        [
            april(
                "recent orders on the same date follow the id",
                [
                    order("b", at: "2026-04-10T12:00:00.000+08:00", charged: 1),
                    order("a2", at: "2026-04-10T12:00:00.000+08:00", charged: 2),
                    order("newest", at: "2026-04-11T12:00:00.000+08:00", charged: 3),
                    order("a10", at: "2026-04-10T12:00:00.000+08:00", charged: 4),
                    order("oldest", at: "2026-04-09T12:00:00.000+08:00", charged: 5),
                    order("A", at: "2026-04-10T12:00:00.000+08:00", charged: 6),
                ]
            ),
            april(
                "every order status",
                OrderStatus.allCases.map {
                    order(
                        $0.rawValue,
                        at: "2026-04-10T12:00:00.000+08:00",
                        charged: "100.25",
                        cost: "40.15",
                        status: $0
                    )
                }
            ),
            april(
                "merged result counts in its own month",
                [
                    order(
                        "a",
                        at: "2026-03-10T12:00:00.000+08:00",
                        charged: 1_000,
                        cost: 600,
                        status: .merged
                    ),
                    order(
                        "b",
                        at: "2026-04-10T12:00:00.000+08:00",
                        charged: 2_000,
                        cost: 900,
                        status: .merged
                    ),
                    ParityOrder(
                        id: "m",
                        dateEpochMillis: "2026-04-10T12:00:00.000+08:00",
                        itemCost: 1_500,
                        chargedAmount: 3_000,
                        mergedSourceIDs: ["a", "b"]
                    ),
                ]
            ),
        ]
    }

    /// 建立現在為台北時間 4 月 15 日中午的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - orders: 全部訂單
    ///   - goal: 月目標金額
    /// - Returns: 案例
    func april(
        _ name: String,
        _ orders: [ParityOrder],
        goal: CanonicalDecimal = 0
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                monthlyGoal: goal,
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
    ///   - status: 訂單狀態
    /// - Returns: 訂單
    func order(
        _ id: String,
        at date: EpochMilliseconds,
        charged: CanonicalDecimal,
        cost: CanonicalDecimal = 0,
        status: OrderStatus = .confirmed
    ) -> ParityOrder {
        ParityOrder(
            id: id,
            status: status,
            dateEpochMillis: date,
            itemCost: cost,
            chargedAmount: charged
        )
    }
}
