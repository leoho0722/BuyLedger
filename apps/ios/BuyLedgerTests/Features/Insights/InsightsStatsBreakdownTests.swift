//
//  InsightsStatsBreakdownTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation
import Testing

@testable import BuyLedger

/// `InsightsStats` 的單元測試，涵蓋成本結構、類別比例與每團毛利排行
struct InsightsStatsBreakdownTests {

    /// 驗證零值成本區塊與未實現訂單不列入，`totalCost` 只累加已實現訂單
    ///
    /// - Note: 兩筆已實現訂單與一筆未實現訂單
    @Test
    func costSegments_零值區塊與未實現訂單_不列入且不累加() {
        // Given
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 1_000,
                itemCost: 500
            ),
            InsightsStatsTestSupport.makeOrder(
                id: "B",
                status: .pickedUp,
                date: TestEnvironment.fixedNow,
                charged: 600,
                itemCost: 300
            ),
            InsightsStatsTestSupport.makeOrder(
                id: "C",
                status: .quoting,
                date: TestEnvironment.fixedNow,
                charged: 2_000,
                itemCost: 900
            ),
        ]

        // When
        let stats = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(stats.totalCost == 800)
        #expect(stats.costSegments.map(\.kind) == [.itemCost])
        #expect(stats.costSegments.first?.value == 800)
    }

    /// 驗證四個成本區塊皆有金額時，`costSegments` 依序帶入金額與對應的語意色調
    @Test
    func costSegments_四區塊皆有金額_依序帶對應語意色調() {
        // Given
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 1_000,
                itemCost: 300,
                domesticShipping: 50,
                internationalShipping: 80
            )
            .rebuilt(feeEntries: [
                OrderFeeEntry(
                    name: "刷卡手續費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: 1_000,
                    origin: .other
                ),
            ]),
        ]

        // When
        let stats = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(
            stats.costSegments.map(\.kind) == [
                .itemCost,
                .domesticShipping,
                .internationalShipping,
                .fee(name: "刷卡手續費"),
            ]
        )
        #expect(stats.costSegments.map(\.value) == [300, 50, 80, 1_000])
        #expect(stats.costSegments.map(\.tone) == [.accent, .teal, .purple, .orange])
    }

    // spectra-scenario: order-fee-items / Insights segments add up to the total cost
    /// 驗證同名費用跨訂單加總成一個區塊，來源國當地運費與商品成本各自一塊，各區塊相加等於總成本
    ///
    /// - Note: 第二筆訂單的來源國當地運費為零，該區塊不列入
    @Test
    func costSegments_同名費用跨訂單加總_區塊相加等於總成本() {
        // Given
        let packaging = OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30)
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 2_000,
                itemCost: 1_000
            )
            .rebuilt(foreignDomesticShipping: 33, feeEntries: [packaging]),
            InsightsStatsTestSupport.makeOrder(
                id: "B",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 1_000,
                itemCost: 500
            )
            .rebuilt(feeEntries: [packaging]),
        ]

        // When
        let stats = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(
            stats.costSegments.map(\.kind) == [
                .itemCost,
                .foreignDomesticShipping,
                .fee(name: "包材費"),
            ]
        )
        #expect(stats.costSegments.map(\.value) == [1_500, 33, 60])
        #expect(stats.totalCost == 1_593)
        #expect(stats.costSegments.map(\.value).reduce(Decimal.zero, +) == 1_593)
    }

    /// 驗證費用依名稱排序後輪流使用橘、粉、黃，第四個費用回到橘色
    @Test
    func costSegments_費用依名稱排序_輪流使用橘粉黃且第四個回到橘() {
        // Given
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 2_000,
                itemCost: 100
            )
            .rebuilt(feeEntries: [
                OrderFeeEntry.fixture(name: "D費用", calculation: .fixedAmount, value: 40),
                OrderFeeEntry.fixture(name: "B費用", calculation: .fixedAmount, value: 20),
            ]),
            InsightsStatsTestSupport.makeOrder(
                id: "B",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 2_000,
                itemCost: 100
            )
            .rebuilt(feeEntries: [
                OrderFeeEntry.fixture(name: "C費用", calculation: .fixedAmount, value: 30),
                OrderFeeEntry.fixture(name: "A費用", calculation: .fixedAmount, value: 10),
            ]),
        ]

        // When
        let stats = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(
            stats.costSegments.map(\.kind) == [
                .itemCost,
                .fee(name: "A費用"),
                .fee(name: "B費用"),
                .fee(name: "C費用"),
                .fee(name: "D費用"),
            ]
        )
        #expect(stats.costSegments.map(\.tone) == [.accent, .orange, .pink, .yellow, .orange])
    }

    /// 驗證金額為零的費用不列入，也不佔用輪流使用的色調，列入的第一個費用取橘色
    @Test
    func costSegments_零值費用_不列入且不佔用輪流色調() {
        // Given
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 1_000,
                itemCost: 100
            )
            .rebuilt(feeEntries: [
                OrderFeeEntry.fixture(name: "A費用", calculation: .fixedAmount, value: 0),
                OrderFeeEntry.fixture(name: "B費用", calculation: .fixedAmount, value: 30),
            ]),
        ]

        // When
        let stats = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(stats.costSegments.map(\.kind) == [.itemCost, .fee(name: "B費用")])
        #expect(stats.costSegments.map(\.tone) == [.accent, .orange])
    }

    /// 驗證費用名稱與固定區塊相同時，兩者各自成一個區塊，不合併也不互相覆蓋
    @Test
    func costSegments_費用與固定區塊同名_各自成區塊() {
        // Given
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 1_000,
                itemCost: 100,
                internationalShipping: 320
            )
            .rebuilt(feeEntries: [
                OrderFeeEntry.fixture(name: "國際運費", calculation: .fixedAmount, value: 50),
            ]),
        ]

        // When
        let stats = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(
            stats.costSegments.map(\.kind) == [
                .itemCost,
                .internationalShipping,
                .fee(name: "國際運費"),
            ]
        )
        #expect(stats.costSegments.map(\.value) == [100, 320, 50])
        #expect(stats.costSegments.map(\.tone) == [.accent, .purple, .orange])
    }

    // spectra-scenario: color-system-foundation / Data types describe colors with tones
    // spectra-scenario: color-system-foundation / Data types describe colors with tones / cost segment tones
    /// 驗證四個固定區塊與三個費用帶入表列的語意色調，費用依名稱排序後依序為橘、粉、黃
    @Test
    func costSegments_四固定區塊與三費用_帶入對應語意色調() {
        // Given
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 2_000,
                itemCost: 100,
                domesticShipping: 50,
                internationalShipping: 80
            )
            .rebuilt(
                foreignDomesticShipping: 33,
                feeEntries: [
                    OrderFeeEntry.fixture(name: "C費用", calculation: .fixedAmount, value: 30),
                    OrderFeeEntry.fixture(name: "A費用", calculation: .fixedAmount, value: 10),
                    OrderFeeEntry.fixture(name: "B費用", calculation: .fixedAmount, value: 20),
                ]
            ),
        ]

        // When
        let stats = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(
            stats.costSegments.map(\.kind) == [
                .itemCost,
                .domesticShipping,
                .internationalShipping,
                .foreignDomesticShipping,
                .fee(name: "A費用"),
                .fee(name: "B費用"),
                .fee(name: "C費用"),
            ]
        )
        #expect(
            stats.costSegments.map(\.tone) == [
                .accent,
                .teal,
                .purple,
                .indigo,
                .orange,
                .pink,
                .yellow,
            ]
        )
    }

    /// 驗證 `categories` 以第一名獲利為分母，負獲利類別的比例夾限為零
    @Test
    func init_第一名為分母_負獲利類別比例為零() {
        // Given
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 100,
                categories: ["beauty"]
            ),
            InsightsStatsTestSupport.makeOrder(
                id: "B",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 0,
                itemCost: 20,
                categories: ["snacks"]
            ),
        ]

        // When
        let breakdown = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        ).categories

        // Then
        #expect(breakdown.map(\.name) == ["beauty", "snacks"])
        #expect(breakdown.map(\.ratio) == [1.0, 0.0])
    }

    /// 驗證 `categories` 遇到第一名獲利為零或負值時，各類別比例都為零
    ///
    /// - Parameter scenario: 第一名與第二名類別的商品成本
    @Test(arguments: [
        CategoryCostScenario(firstItemCost: Decimal(0), secondItemCost: Decimal(0)),
        CategoryCostScenario(firstItemCost: Decimal(50), secondItemCost: Decimal(80)),
    ])
    func init_第一名獲利為零或負_各類別比例全為零(scenario: CategoryCostScenario) {
        // Given
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "A",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 0,
                itemCost: scenario.firstItemCost,
                categories: ["beauty"]
            ),
            InsightsStatsTestSupport.makeOrder(
                id: "B",
                status: .delivered,
                date: TestEnvironment.fixedNow,
                charged: 0,
                itemCost: scenario.secondItemCost,
                categories: ["snacks"]
            ),
        ]

        // When
        let breakdown = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        ).categories

        // Then
        #expect(breakdown.map(\.ratio) == [0.0, 0.0])
    }

    /// 驗證 `campaignProfitRanking` 依毛利由高到低排序並排除沒有訂單的開團，名次由 1 起算，第一名比例為 1
    @Test
    func campaignProfitRanking_依毛利遞減且排除無訂單開團_名次由一起算() {
        // Given
        let campaigns = [
            Campaign(
                id: "1",
                name: "A團",
                openDate: Date(timeIntervalSince1970: 0),
                status: .ongoing,
                notes: ""
            ),
            Campaign(
                id: "2",
                name: "B團",
                openDate: Date(timeIntervalSince1970: 0),
                status: .ongoing,
                notes: ""
            ),
            Campaign(
                id: "3",
                name: "C團",
                openDate: Date(timeIntervalSince1970: 0),
                status: .ongoing,
                notes: ""
            ),
        ]
        let orders = [
            InsightsStatsTestSupport.makeOrder(
                id: "O1",
                status: .delivered,
                date: Date(timeIntervalSince1970: 0),
                charged: 500,
                campaignNames: ["A團"]
            ),
            InsightsStatsTestSupport.makeOrder(
                id: "O2",
                status: .delivered,
                date: Date(timeIntervalSince1970: 0),
                charged: 2_000,
                campaignNames: ["B團"]
            ),
        ]

        // When
        let ranks = InsightsStats.campaignProfitRanking(campaigns: campaigns, orders: orders)

        // Then
        #expect(ranks.map(\.campaignName) == ["B團", "A團"])
        #expect(ranks.map(\.rank) == [1, 2])
        #expect(ranks.first?.ratio == 1.0)
    }
}

// MARK: - Nested Types

extension InsightsStatsBreakdownTests {

    /// 一組第一名與第二名類別商品成本的測試資料
    struct CategoryCostScenario: Sendable {

        /// 第一名類別的商品成本，使其獲利為零或負值
        let firstItemCost: Decimal

        /// 第二名類別的商品成本
        let secondItemCost: Decimal
    }
}
