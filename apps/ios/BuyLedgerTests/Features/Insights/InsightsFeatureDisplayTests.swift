//
//  InsightsFeatureDisplayTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `InsightsFeature.State` 的單元測試，涵蓋圖表資料與星期標籤
struct InsightsFeatureDisplayTests {

    /// 驗證 State 將走勢段轉成長條圖資料時沿用標籤、獲利數值與英文金額描述
    @Test
    func trendBars_走勢段_沿用標籤並轉為數值與金額描述() {
        // Given
        let state = InsightsFeature.State()
        let buckets = [
            InsightsTrendBucket(label: "05/13", profit: 1_000),
            InsightsTrendBucket(label: "05/14", profit: -250),
        ]

        // When
        let bars = state.trendBars(buckets, locale: AppLanguage.english.locale)

        // Then
        #expect(bars.map(\.label) == ["05/13", "05/14"])
        #expect(bars.map(\.value) == [1_000, -250])
        #expect(bars.map(\.valueDescription) == ["NT$1,000", "-NT$250"])
    }

    /// 驗證 State 依語言回傳由週一至週日的星期縮寫，順序以記錄的行事曆為準
    ///
    /// - Parameter scenario: App 顯示語言與預期的星期縮寫
    @Test(arguments: [
        WeekdayCase(language: .traditionalChinese, expected: ["一", "二", "三", "四", "五", "六", "日"]),
        WeekdayCase(language: .english, expected: ["M", "T", "W", "T", "F", "S", "S"]),
    ])
    func weekdayLabels_各語言_由週一排到週日(scenario: WeekdayCase) {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        var state = InsightsFeature.State()
        state.dateContext = InsightsDateContext(
            now: Date(timeIntervalSince1970: 0),
            calendar: calendar
        )

        // When
        let labels = state.weekdayLabels(locale: scenario.language.locale)

        // Then
        #expect(labels == scenario.expected)
    }

    /// 驗證 State 尚未記錄日期脈絡時，星期縮寫為空陣列
    @Test
    func weekdayLabels_尚未記錄日期脈絡_回傳空陣列() {
        // Given
        let state = InsightsFeature.State()

        // When
        let labels = state.weekdayLabels(locale: AppLanguage.english.locale)

        // Then
        #expect(labels.isEmpty)
    }

    /// 驗證 State 將成本區塊轉成圓餅圖區段時保留順序、標題、金額、金額描述與語意色調
    @Test
    func costDonutSlices_成本區塊_保留順序並換算金額與色調() {
        // Given
        let state = InsightsFeature.State()
        let segments = [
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
        ]

        // When
        let slices = state.costDonutSlices(segments, locale: AppLanguage.english.locale)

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

    /// 驗證費用名稱與固定區塊相同時，圓餅圖區段的識別值不同，費用標題原樣保留
    @Test
    func costDonutSlices_費用與固定區塊同名_識別值與標題各自區分() {
        // Given
        let state = InsightsFeature.State()
        let segments = [
            InsightsCostSegment(
                kind: .internationalShipping,
                title: .catalog("orders.detail.label.internationalShipping"),
                value: 320,
                tone: .purple
            ),
            InsightsCostSegment(
                kind: .fee(name: "國際運費"),
                title: .verbatim("國際運費"),
                value: 50,
                tone: .orange
            ),
        ]

        // When
        let slices = state.costDonutSlices(segments, locale: AppLanguage.english.locale)

        // Then
        #expect(slices.map(\.id) == ["internationalShipping", "fee:國際運費"])
        #expect(
            slices.map(\.title) == [
                .catalog("orders.detail.label.internationalShipping"),
                .verbatim("國際運費"),
            ]
        )
    }
}

// MARK: - Nested Types

extension InsightsFeatureDisplayTests {

    /// 星期標籤的測試案例：App 顯示語言與預期由週一至週日的星期縮寫
    struct WeekdayCase: Sendable {

        /// App 顯示語言
        let language: AppLanguage

        /// 預期由週一至週日的星期縮寫
        let expected: [String]
    }
}
