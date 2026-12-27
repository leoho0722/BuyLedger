//
//  InsightsHeatmapTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `InsightsHeatmap` 的單元測試，涵蓋星期標籤的語言與順序，以及無障礙摘要
struct InsightsHeatmapTests {

    // spectra-scenario: analytics-trend-comparison / Heatmap weekday labels follow the app language
    // spectra-scenario: analytics-trend-comparison / Heatmap weekday labels follow the app language / labels per app language
    /// 驗證星期縮寫依 App 語言顯示，並由週一排到週日
    ///
    /// - Parameter scenario: App 顯示語言與預期的星期縮寫
    @Test(
        "星期縮寫依 App 語言由週一排到週日",
        arguments: [
            WeekdayScenario(
                language: .traditionalChinese,
                expected: ["一", "二", "三", "四", "五", "六", "日"]
            ),
            WeekdayScenario(
                language: .english,
                expected: ["M", "T", "W", "T", "F", "S", "S"]
            ),
        ]
    )
    func weekdayLabels_各語言_由週一排到週日(scenario: WeekdayScenario) {
        // Given
        let heatmap = InsightsHeatmap(cells: [:], maxCount: 1)

        // When
        let labels = heatmap.weekdayLabels(locale: scenario.language.locale)

        // Then
        #expect(labels == scenario.expected)
    }

    // spectra-scenario: chart-accessibility / Empty chart announces absence of data
    /// 驗證期間內沒有訂單時，摘要說明沒有訂單，不朗讀最高筆數
    @Test("沒有訂單時摘要不朗讀最高筆數")
    func accessibilitySummary_有沒有訂單_沒有時說明沒有訂單() {
        // Given
        let language = AppLanguage.traditionalChinese
        let empty = InsightsHeatmap(cells: [:], maxCount: 1)
        let filled = InsightsHeatmap(cells: [.init(week: 7, weekday: 0): 3], maxCount: 3)

        // When
        let summaries = [empty, filled].map { language.resolve($0.accessibilitySummary) }

        // Then
        #expect(
            summaries == [
                "下單熱力圖，過去 8 週沒有訂單",
                "下單熱力圖，涵蓋過去 8 週，最高單日 3 單",
            ]
        )
    }
}

// MARK: - Nested Types

extension InsightsHeatmapTests {

    /// App 顯示語言與預期由週一至週日的星期縮寫
    struct WeekdayScenario: Sendable {

        /// App 顯示語言
        let language: AppLanguage

        /// 預期由週一至週日的星期縮寫
        let expected: [String]
    }
}
