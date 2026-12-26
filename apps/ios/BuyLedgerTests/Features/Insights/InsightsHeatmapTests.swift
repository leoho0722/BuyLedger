//
//  InsightsHeatmapTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `InsightsHeatmap` 的單元測試，涵蓋星期標籤的語言與順序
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
