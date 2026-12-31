//
//  BLDonutChartTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/8.
//

import Accessibility
import Foundation
import SwiftUI
import Testing

@testable import BuyLedger

/// `BLDonutChart` 的無障礙文字與區段識別，涵蓋未提供時依環境 `locale` 解析預設 key 的行為，以及名稱相同的區段
struct BLDonutChartTests {

    /// 驗證英文 locale 下，未提供的無障礙文字依 `locale` 解析為英文預設文字
    @Test
    func init_未提供標題_依英文環境解析預設文字() {
        // Given
        let locale = AppLanguage.english.locale

        // When
        let titles = BLDonutChart.ChartAccessibilityDescriptor.Titles(
            axisX: nil,
            axisY: nil,
            series: nil,
            locale: locale
        )

        // Then
        #expect(titles.axisX == "Category")
        #expect(titles.axisY == "Share")
        #expect(titles.series == "Donut Chart")
    }

    /// 驗證正體中文 locale 下，未提供的無障礙文字依 `locale` 解析為正體中文預設文字
    @Test
    func init_未提供標題_依正體中文環境解析預設文字() {
        // Given
        let locale = AppLanguage.traditionalChinese.locale

        // When
        let titles = BLDonutChart.ChartAccessibilityDescriptor.Titles(
            axisX: nil,
            axisY: nil,
            series: nil,
            locale: locale
        )

        // Then
        #expect(titles.axisX == "類別")
        #expect(titles.axisY == "占比")
        #expect(titles.series == "圈狀圖")
    }

    /// 驗證提供的無障礙文字原樣使用，不因 `locale` 改寫
    @Test
    func init_提供標題_原樣使用() {
        // Given
        let locale = AppLanguage.english.locale

        // When
        let titles = BLDonutChart.ChartAccessibilityDescriptor.Titles(
            axisX: "餐飲",
            axisY: "金額",
            series: "成本結構",
            locale: locale
        )

        // Then
        #expect(titles.axisX == "餐飲")
        #expect(titles.axisY == "金額")
        #expect(titles.series == "成本結構")
    }

    /// 驗證英文 locale 下，多筆區段的無障礙摘要以英文敘述帶入類別數，以及占比最高的名稱與金額描述
    @Test
    func summary_多筆區段在英文環境_回傳完整英文描述() {
        // Given
        let segments = [
            BLDonutSegment(
                id: "dining",
                label: "Dining",
                value: 420,
                color: .blAccent,
                valueDescription: "NT$420"
            ),
            BLDonutSegment(
                id: "transport",
                label: "Transport",
                value: 180,
                color: .blGreen,
                valueDescription: "NT$180"
            ),
            BLDonutSegment(
                id: "shopping",
                label: "Shopping",
                value: 300,
                color: .blOrange,
                valueDescription: "NT$300"
            ),
        ]

        // When
        let summary = makeDescriptor(segments).summary(locale: AppLanguage.english.locale)

        // Then
        #expect(summary == "Donut chart, 3 categories in total, highest share is Dining NT$420")
    }

    /// 驗證正體中文 locale 下，多筆區段的無障礙摘要以中文敘述帶入類別數，以及占比最高的名稱與金額描述
    @Test
    func summary_多筆區段在正體中文環境_回傳完整中文描述() {
        // Given
        let segments = [
            BLDonutSegment(
                id: "dining",
                label: "餐飲",
                value: 420,
                color: .blAccent,
                valueDescription: "NT$420"
            ),
            BLDonutSegment(
                id: "transport",
                label: "交通",
                value: 180,
                color: .blGreen,
                valueDescription: "NT$180"
            ),
            BLDonutSegment(
                id: "shopping",
                label: "購物",
                value: 300,
                color: .blOrange,
                valueDescription: "NT$300"
            ),
        ]

        // When
        let summary = makeDescriptor(segments)
            .summary(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(summary == "圈狀圖，共 3 個類別，占比最高為 餐飲 NT$420")
    }

    /// 驗證沒有區段時，英文 locale 下的無障礙摘要回傳英文無資料文字
    @Test
    func summary_沒有區段在英文環境_回傳無資料文字() {
        // Given
        let segments: [BLDonutSegment] = []

        // When
        let summary = makeDescriptor(segments).summary(locale: AppLanguage.english.locale)

        // Then
        #expect(summary == "Donut chart, no data")
    }

    /// 驗證沒有區段時，正體中文 locale 下的無障礙摘要回傳中文無資料文字
    @Test
    func summary_沒有區段在正體中文環境_回傳無資料文字() {
        // Given
        let segments: [BLDonutSegment] = []

        // When
        let summary = makeDescriptor(segments)
            .summary(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(summary == "圈狀圖，目前沒有資料")
    }

    // spectra-scenario: order-fee-items / A fee item named like a fixed segment stays separate
    // spectra-scenario: chart-accessibility / A chart is navigable as a chart
    /// 驗證兩個區段名稱相同但識別不同時，無障礙描述保留兩個資料點，類別軸列出的是顯示名稱而不是識別值，並帶有座標軸名稱、資料序列與依序的數值
    ///
    /// - Throws: 取不到類別軸或資料序列時由 `#require` 丟出
    /// - Note: 描述的類別值是 VoiceOver 會念出的文字，所以用名稱；配色才以識別值區分，同名的兩個資料點不去重
    /// - Note: `AXDataPointValue.category` 在 Swift 不公開，資料點以朗讀標籤確認兩筆都在；數值以 KVC 讀取
    @Test
    func makeChartDescriptor_名稱相同但識別不同的區段_類別軸列出兩個顯示名稱() throws {
        // Given
        let segments = [
            BLDonutSegment(
                id: "internationalShipping",
                label: "國際運費",
                value: 320,
                color: .blPink,
                valueDescription: "NT$320"
            ),
            BLDonutSegment(
                id: "fee:國際運費",
                label: "國際運費",
                value: 50,
                color: .blOrange,
                valueDescription: "NT$50"
            ),
        ]
        let descriptor = BLDonutChart.ChartAccessibilityDescriptor(
            segments: segments,
            axisXTitle: "類別",
            axisYTitle: "占比",
            seriesName: "成本結構"
        )

        // When
        let chartDescriptor = descriptor.makeChartDescriptor()

        // Then
        let categoryAxis = try #require(chartDescriptor.xAxis as? AXCategoricalDataAxisDescriptor)
        let series = try #require(chartDescriptor.series.first)
        let valueAxis = try #require(chartDescriptor.yAxis)
        #expect(categoryAxis.title == "類別")
        #expect(categoryAxis.categoryOrder == ["國際運費", "國際運費"])
        #expect(valueAxis.title == "占比")
        #expect(chartDescriptor.series.count == 1)
        #expect(series.name == "成本結構")
        #expect(series.dataPoints.map(\.label) == ["NT$320", "NT$50"])
        #expect(
            series.dataPoints.map { $0.yValue?.value(forKey: "number") as? Double }
                == [320, 50]
        )
    }

    /// 驗證兩個區段名稱相同時，無障礙摘要仍以名稱朗讀占比最高的區段，且類別數為 2
    @Test
    func summary_名稱相同的區段_以名稱朗讀且計為兩個類別() {
        // Given
        let segments = [
            BLDonutSegment(
                id: "internationalShipping",
                label: "國際運費",
                value: 320,
                color: .blPink,
                valueDescription: "NT$320"
            ),
            BLDonutSegment(
                id: "fee:國際運費",
                label: "國際運費",
                value: 50,
                color: .blOrange,
                valueDescription: "NT$50"
            ),
        ]

        // When
        let summary = makeDescriptor(segments)
            .summary(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(summary == "圈狀圖，共 2 個類別，占比最高為 國際運費 NT$320")
    }
}

// MARK: - Private Method

private extension BLDonutChartTests {

    /// 建立只用來讀取摘要的描述，標題不影響摘要
    ///
    /// - Parameter segments: 圖表的資料
    /// - Returns: 標題都是空字串的描述
    func makeDescriptor(
        _ segments: [BLDonutSegment]
    ) -> BLDonutChart.ChartAccessibilityDescriptor {
        BLDonutChart.ChartAccessibilityDescriptor(
            segments: segments,
            axisXTitle: "",
            axisYTitle: "",
            seriesName: ""
        )
    }
}
