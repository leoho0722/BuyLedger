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

    // spectra-scenario: order-category-assignment / Two categories with equal profit
    /// 驗證獲利相同的類別依名稱排列且名稱中的數字依數值比較，獲利較高的類別仍排在最前
    @Test
    func categories_獲利相同_依名稱排列() {
        // Given
        let orders = [
            makeCategoryOrder(id: "1", category: "Item 10", profit: 500),
            makeCategoryOrder(id: "2", category: "Item 2", profit: 500),
            makeCategoryOrder(id: "3", category: "snacks", profit: 800),
        ]

        // When
        let categories = InsightsStats(
            orders: orders,
            range: .twelveMonths,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        ).categories

        // Then
        #expect(categories.map(\.name) == ["snacks", "Item 2", "Item 10"])
    }

    // spectra-scenario: order-category-assignment / Recomputing keeps the order of tied categories
    /// 驗證十二個獲利相同的類別依名稱中的數字由小到大排列，重算二十次的順序都相同
    @Test
    func categories_多個類別獲利相同_重算後順序不變() {
        // Given
        let orders = [7, 12, 3, 10, 1, 9, 5, 11, 2, 8, 6, 4].map {
            makeCategoryOrder(id: "O\($0)", category: "Item \($0)", profit: 500)
        }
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

        // When
        let results = (0..<20).map { _ in
            InsightsStats(
                orders: orders,
                range: .twelveMonths,
                referenceDate: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            ).categories.map(\.name)
        }

        // Then
        #expect(results == Array(repeating: expectedNames, count: 20))
    }

    // spectra-scenario: campaign-analytics-surfaces / Profit ranking is shown
    // spectra-scenario: campaign-analytics-surfaces / Profit ranking is shown / profit ranking order
    /// 驗證 `campaignProfitRanking` 依毛利由高到低排序並排除沒有訂單的開團，名次由 1 起算，第一名比例為 1
    @Test
    func campaignProfitRanking_依毛利遞減且排除無訂單開團_名次由一起算() {
        // Given
        let campaigns = ["Camp-A", "Camp-B", "Camp-C", "Camp-D"].map {
            makeCampaign(id: $0, name: $0)
        }
        let orders = [
            makeCampaignOrder(id: "O1", campaign: "Camp-A", profit: 3_000),
            makeCampaignOrder(id: "O2", campaign: "Camp-B", profit: 1_200),
            makeCampaignOrder(id: "O3", campaign: "Camp-C", profit: 4_500),
        ]

        // When
        let ranks = InsightsStats.campaignProfitRanking(campaigns: campaigns, orders: orders)

        // Then
        #expect(ranks.map(\.campaignName) == ["Camp-C", "Camp-A", "Camp-B"])
        #expect(ranks.map(\.rank) == [1, 2, 3])
        #expect(ranks.first?.ratio == 1.0)
    }

    // spectra-scenario: campaign-analytics-surfaces / Campaigns with equal profit
    /// 驗證毛利相同的開團依名稱排列且名稱中的數字依數值比較，毛利較高的開團仍排在最前，名次依序編號
    @Test
    func campaignProfitRanking_毛利相同_依名稱排列() {
        // Given
        let campaigns = ["Item 10", "Item 2", "Tea"].enumerated().map { index, name in
            makeCampaign(id: "\(index)", name: name)
        }
        let orders = [
            makeCampaignOrder(id: "1", campaign: "Item 10", profit: 500),
            makeCampaignOrder(id: "2", campaign: "Item 2", profit: 500),
            makeCampaignOrder(id: "3", campaign: "Tea", profit: 800),
        ]

        // When
        let ranks = InsightsStats.campaignProfitRanking(campaigns: campaigns, orders: orders)

        // Then
        #expect(ranks.map(\.campaignName) == ["Tea", "Item 2", "Item 10"])
        #expect(ranks.map(\.rank) == [1, 2, 3])
    }

    // spectra-scenario: campaign-analytics-surfaces / Campaigns with equal profit and the same name
    /// 驗證毛利與名稱都相同的開團依編號的位元組順序排列，不沿用輸入的順序
    @Test
    func campaignProfitRanking_毛利與名稱都相同_依編號排列() {
        // Given
        let campaigns = ["b", "a2", "A", "a10"].map { makeCampaign(id: $0, name: "Tea") }
        let orders = [makeCampaignOrder(id: "1", campaign: "Tea", profit: 500)]

        // When
        let ranks = InsightsStats.campaignProfitRanking(campaigns: campaigns, orders: orders)

        // Then
        #expect(ranks.map(\.id) == ["A", "a10", "a2", "b"])
    }

    // spectra-scenario: campaign-analytics-surfaces / Campaigns with equal profit whose names differ in Unicode form
    /// 驗證名稱只差 Unicode 形式且毛利相同的開團依名稱的 Unicode 純量值排列，不直接改比編號
    ///
    /// - Note: 分解形式以 U+304B 開頭，排在 U+304C 之前；`String` 的相等判斷視兩者為同名
    @Test
    func campaignProfitRanking_名稱只差Unicode形式_依純量值排列() {
        // Given
        let composed = "\u{304C}"
        let decomposed = "\u{304B}\u{3099}"
        let campaigns = [
            makeCampaign(id: "1", name: composed),
            makeCampaign(id: "2", name: decomposed),
        ]
        let orders = [makeCampaignOrder(id: "1", campaign: composed, profit: 500)]

        // When
        let ranks = InsightsStats.campaignProfitRanking(campaigns: campaigns, orders: orders)

        // Then
        #expect(ranks.map(\.id) == ["2", "1"])
    }

    /// 驗證全部開團都虧損時比例為 0，不以虧損金額算出範圍外的比例
    @Test
    func campaignProfitRanking_全部開團都虧損_比例為零() {
        // Given
        let campaigns = ["A團", "B團"].map { makeCampaign(id: $0, name: $0) }
        let orders = [
            makeCampaignOrder(id: "O1", campaign: "A團", profit: -50),
            makeCampaignOrder(id: "O2", campaign: "B團", profit: -300),
        ]

        // When
        let ranks = InsightsStats.campaignProfitRanking(campaigns: campaigns, orders: orders)

        // Then
        #expect(ranks.map(\.campaignName) == ["A團", "B團"])
        #expect(ranks.map(\.ratio) == [0, 0])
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

// MARK: - Private Method

private extension InsightsStatsBreakdownTests {

    /// 建立只屬於一個類別、沒有成本的已交付訂單，獲利等於收款金額
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - category: 商品類別
    ///   - profit: 訂單獲利
    /// - Returns: 建立的測試訂單
    func makeCategoryOrder(id: String, category: String, profit: Decimal) -> LedgerOrder {
        InsightsStatsTestSupport.makeOrder(
            id: id,
            status: .delivered,
            date: TestEnvironment.fixedNow,
            charged: profit,
            categories: [category]
        )
    }

    /// 建立進行中的開團
    ///
    /// - Parameters:
    ///   - id: 開團識別值
    ///   - name: 開團名稱
    /// - Returns: 建立的測試開團
    func makeCampaign(id: String, name: String) -> Campaign {
        Campaign(
            id: id,
            name: name,
            openDate: Date(timeIntervalSince1970: 0),
            status: .ongoing,
            notes: ""
        )
    }

    /// 建立只屬於一個開團、沒有成本的已交付訂單，毛利等於收款金額
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - campaign: 開團名稱
    ///   - profit: 訂單毛利
    /// - Returns: 建立的測試訂單
    func makeCampaignOrder(id: String, campaign: String, profit: Decimal) -> LedgerOrder {
        InsightsStatsTestSupport.makeOrder(
            id: id,
            status: .delivered,
            date: TestEnvironment.fixedNow,
            charged: profit,
            campaignNames: [campaign]
        )
    }
}
