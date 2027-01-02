//
//  InsightsAnalyticsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `InsightsAnalytics` 的單元測試，涵蓋成本區塊的標題與色調，以及圖表與成長率的文字
struct InsightsAnalyticsTests {

    // MARK: - Properties

    /// 分析頁統計內容的建立方式
    private let support = InsightsTestSupport()

    // spectra-scenario: color-system-foundation / Data types describe colors with tones
    // spectra-scenario: color-system-foundation / Data types describe colors with tones / cost segment tones
    /// 驗證四個固定區塊與三項費用帶入表列的標題與語意色調，費用依順序為橘、粉、黃
    @Test("固定成本與三項費用帶入各自的標題與色調")
    @MainActor
    func init_四固定區塊與三費用_帶入對應標題與語意色調() {
        // Given
        let items = [
            makeItem(SharedPresentation.insights.InsightsCostKind.ItemCost.shared),
            makeItem(SharedPresentation.insights.InsightsCostKind.DomesticShipping.shared),
            makeItem(SharedPresentation.insights.InsightsCostKind.InternationalShipping.shared),
            makeItem(SharedPresentation.insights.InsightsCostKind.ForeignDomesticShipping.shared),
            makeItem(SharedPresentation.insights.InsightsCostKind.Fee(name: "A費用")),
            makeItem(SharedPresentation.insights.InsightsCostKind.Fee(name: "B費用")),
            makeItem(SharedPresentation.insights.InsightsCostKind.Fee(name: "C費用")),
        ]

        // When
        let segments = makeAnalytics(costSegments: items).costSegments

        // Then
        #expect(
            segments.map(\.kind) == [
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
            segments.map(\.title) == [
                .catalog("orders.detail.label.itemCost"),
                .catalog("orders.detail.label.localShipping"),
                .catalog("orders.detail.label.internationalShipping"),
                .catalog("orders.detail.label.foreignLocalShipping"),
                .verbatim("A費用"),
                .verbatim("B費用"),
                .verbatim("C費用"),
            ]
        )
        #expect(
            segments.map(\.tone) == [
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

    /// 驗證費用的色調只依費用之間的順序輪流，前面有幾個固定區塊都從橘色開始，第四項費用回到橘色
    @Test("費用輪流使用橘、粉、黃，第四項回到橘色")
    @MainActor
    func init_四項費用_第四項回到橘色() {
        // Given
        let items = [
            makeItem(SharedPresentation.insights.InsightsCostKind.ItemCost.shared),
            makeItem(SharedPresentation.insights.InsightsCostKind.Fee(name: "A費用")),
            makeItem(SharedPresentation.insights.InsightsCostKind.Fee(name: "B費用")),
            makeItem(SharedPresentation.insights.InsightsCostKind.Fee(name: "C費用")),
            makeItem(SharedPresentation.insights.InsightsCostKind.Fee(name: "D費用")),
        ]

        // When
        let segments = makeAnalytics(costSegments: items).costSegments

        // Then
        #expect(segments.map(\.tone) == [.accent, .orange, .pink, .yellow, .orange])
    }

    /// 驗證費用名稱與固定區塊相同時，兩個項目的識別值不同，費用標題原樣保留
    @Test("費用和固定區塊同名時，識別值與標題各自區分")
    @MainActor
    func costSlices_費用與固定區塊同名_識別值與標題各自區分() {
        // Given
        let analytics = makeAnalytics(costSegments: [
            makeItem(
                SharedPresentation.insights.InsightsCostKind.InternationalShipping.shared,
                amount: "320"
            ),
            makeItem(
                SharedPresentation.insights.InsightsCostKind.Fee(name: "國際運費"),
                amount: "50"
            ),
        ])

        // When
        let slices = analytics.costSlices(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(slices.map(\.id) == ["internationalShipping", "fee:國際運費"])
        #expect(
            slices.map(\.title) == [
                .catalog("orders.detail.label.internationalShipping"),
                .verbatim("國際運費"),
            ]
        )
        #expect(slices.map(\.value) == [320, 50])
        #expect(slices.map(\.tone) == [.purple, .orange])
    }

    /// 驗證成本區塊轉成成本結構卡的項目時，保留順序、標題、金額、英文金額描述與色調
    @Test("成本區塊轉成項目時保留順序並換算金額")
    func costSlices_成本區塊_保留順序並換算金額與色調() {
        // Given
        let analytics = support.makeAnalytics(costSegments: [
            InsightsCostSegment(
                kind: .itemCost,
                title: .catalog("orders.detail.label.itemCost"),
                value: 300,
                tone: .accent
            ),
            InsightsCostSegment(
                kind: .fee(name: "刷卡手續費"),
                title: .verbatim("刷卡手續費"),
                value: 1_000,
                tone: .orange
            ),
        ])

        // When
        let slices = analytics.costSlices(locale: AppLanguage.english.locale)

        // Then
        #expect(slices.map(\.id) == ["itemCost", "fee:刷卡手續費"])
        #expect(
            slices.map(\.title) == [
                .catalog("orders.detail.label.itemCost"),
                .verbatim("刷卡手續費"),
            ]
        )
        #expect(slices.map(\.value) == [300, 1_000])
        #expect(slices.map(\.valueDescription) == ["NT$300", "NT$1,000"])
        #expect(slices.map(\.tone) == [.accent, .orange])
    }

    /// 驗證成本金額讀不懂時項目仍列出「—」，但沒有可以計算占比的數值
    @Test("金額讀不懂的成本列出「—」而且沒有數值")
    func costSlices_金額讀不懂_顯示佔位符號而且沒有數值() {
        // Given
        let analytics = support.makeAnalytics(costSegments: [
            InsightsCostSegment(
                kind: .itemCost,
                title: .catalog("orders.detail.label.itemCost"),
                value: nil,
                tone: .accent
            ),
        ])

        // When
        let slices = analytics.costSlices(locale: AppLanguage.english.locale)

        // Then
        #expect(slices.map(\.valueDescription) == ["—"])
        #expect(slices.map(\.value) == [nil])
    }

    /// 驗證走勢段轉成長條圖資料時沿用標籤、獲利數值與英文金額描述
    @Test("走勢段轉成長條時沿用標籤並換算金額")
    func trendBars_走勢段_沿用標籤並轉為數值與金額描述() {
        // Given
        let analytics = support.makeAnalytics(trend: [
            InsightsTrendBucket(label: "05/13", profit: 1_000),
            InsightsTrendBucket(label: "05/14", profit: -250),
        ])

        // When
        let bars = analytics.trendBars(locale: AppLanguage.english.locale)

        // Then
        #expect(bars.map(\.label) == ["05/13", "05/14"])
        #expect(bars.map(\.value) == [1_000, -250])
        #expect(bars.map(\.valueDescription) == ["NT$1,000", "-NT$250"])
    }

    /// 驗證某一段的獲利讀不懂時不畫長條，不當成 0，其他段不受影響
    @Test("獲利讀不懂的期間不畫長條")
    func trendBars_某段獲利讀不懂_不畫該段() {
        // Given
        let analytics = support.makeAnalytics(trend: [
            InsightsTrendBucket(label: "26/03", profit: nil),
            InsightsTrendBucket(label: "26/04", profit: 830),
        ])

        // When
        let bars = analytics.trendBars(locale: AppLanguage.english.locale)

        // Then
        #expect(bars.map(\.label) == ["26/04"])
        #expect(bars.map(\.value) == [830])
    }

    /// 驗證各種比較結果的成長率文字與方向：沒有比較值時交給畫面顯示說明，讀不懂時顯示「—」
    ///
    /// - Parameter scenario: 比較結果與預期的文字、方向
    @Test(
        "成長率的文字與方向依比較結果決定",
        arguments: [
            ProfitChangeScenario(
                change: .ratio(Decimal(literal: "0.185")),
                expectedText: "↑ 18.5%",
                expectedTrend: .up
            ),
            ProfitChangeScenario(
                change: .ratio(Decimal(literal: "-0.25")),
                expectedText: "↓ 25.0%",
                expectedTrend: .down
            ),
            ProfitChangeScenario(
                change: .noComparison,
                expectedText: nil,
                expectedTrend: .unavailable
            ),
            ProfitChangeScenario(
                change: .unreadable,
                expectedText: "—",
                expectedTrend: .unavailable
            ),
        ]
    )
    func profitChangeText_各種比較結果_文字與方向一致(scenario: ProfitChangeScenario) {
        // Given
        let analytics = support.makeAnalytics(profitChange: scenario.change)

        // When
        let text = analytics.profitChangeText(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(text == scenario.expectedText)
        #expect(analytics.profitTrend == scenario.expectedTrend)
    }
}

// MARK: - Nested Types

extension InsightsAnalyticsTests {

    /// 一種比較結果與預期的成長率文字、方向
    struct ProfitChangeScenario: Sendable {

        /// 和上期的比較結果
        let change: InsightsAnalytics.ProfitChange

        /// 預期的成長率文字
        let expectedText: String?

        /// 預期的成長方向
        let expectedTrend: BLTrend
    }
}

// MARK: - Private Method

private extension InsightsAnalyticsTests {

    /// 建立共用模組的成本區塊
    ///
    /// - Parameters:
    ///   - kind: 成本的種類
    ///   - amount: 金額的字串
    /// - Returns: 共用模組的成本區塊
    func makeItem(
        _ kind: any SharedPresentation.insights.InsightsCostKind,
        amount: String = "100"
    ) -> SharedPresentation.insights.InsightsCostItem {
        SharedPresentation.insights.InsightsCostItem(kind: kind, amount: amount)
    }

    /// 由共用模組的成本區塊建立畫面的統計，數值讀不懂時測試失敗
    ///
    /// - Parameter costSegments: 依顯示順序的成本區塊
    /// - Returns: 只有成本結構的統計
    @MainActor
    func makeAnalytics(
        costSegments: [SharedPresentation.insights.InsightsCostItem]
    ) -> InsightsAnalytics {
        InsightsAnalytics(
            support.makeSharedAnalytics(costSegments: costSegments),
            reader: .failingOnUnreadable
        )
    }
}
