//
//  BLBarChartTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/8.
//

import Accessibility
import Foundation
import Testing

@testable import BuyLedger

/// `BLBarChart` 的無障礙文字，涵蓋未提供時依環境 `locale` 解析預設 key 的行為
struct BLBarChartTests {

    /// 驗證英文 locale 下，未提供的無障礙文字依 `locale` 解析為英文預設文字
    @Test
    func init_未提供標題_依英文環境解析預設文字() {
        // Given
        let locale = AppLanguage.english.locale

        // When
        let titles = BLBarChart.ChartAccessibilityDescriptor.Titles(
            axisX: nil,
            axisY: nil,
            series: nil,
            locale: locale
        )

        // Then
        #expect(titles.axisX == "Item")
        #expect(titles.axisY == "Value")
        #expect(titles.series == "Bar Chart")
    }

    /// 驗證正體中文 locale 下，未提供的無障礙文字依 `locale` 解析為正體中文預設文字
    @Test
    func init_未提供標題_依正體中文環境解析預設文字() {
        // Given
        let locale = AppLanguage.traditionalChinese.locale

        // When
        let titles = BLBarChart.ChartAccessibilityDescriptor.Titles(
            axisX: nil,
            axisY: nil,
            series: nil,
            locale: locale
        )

        // Then
        #expect(titles.axisX == "項目")
        #expect(titles.axisY == "數值")
        #expect(titles.series == "長條圖")
    }

    /// 驗證提供的無障礙文字原樣使用，不因 `locale` 改寫
    @Test
    func init_提供標題_原樣使用() {
        // Given
        let locale = AppLanguage.english.locale

        // When
        let titles = BLBarChart.ChartAccessibilityDescriptor.Titles(
            axisX: "時段",
            axisY: "淨獲利",
            series: "月份走勢",
            locale: locale
        )

        // Then
        #expect(titles.axisX == "時段")
        #expect(titles.axisY == "淨獲利")
        #expect(titles.series == "月份走勢")
    }

    /// 驗證英文 locale 下，多筆資料的無障礙摘要以英文敘述帶入點數，以及最高與最低的標籤與金額描述
    @Test
    func summary_英文環境多筆資料_回傳完整英文描述() {
        // Given
        let data = [
            BLBarChartValue(label: "Jan", value: 82, valueDescription: "NT$82"),
            BLBarChartValue(label: "Feb", value: 126, valueDescription: "NT$126"),
            BLBarChartValue(label: "Mar", value: 96, valueDescription: "NT$96"),
            BLBarChartValue(label: "Apr", value: 142, valueDescription: "NT$142"),
        ]

        // When
        let summary = makeDescriptor(data).summary(locale: AppLanguage.english.locale)

        // Then
        #expect(summary == "Bar chart, 4 periods in total, highest Apr NT$142, lowest Jan NT$82")
    }

    /// 驗證正體中文 locale 下，多筆資料的無障礙摘要以中文敘述帶入點數，以及最高與最低的標籤與金額描述
    @Test
    func summary_正體中文環境多筆資料_回傳完整中文描述() {
        // Given
        let data = [
            BLBarChartValue(label: "1 月", value: 82, valueDescription: "NT$82"),
            BLBarChartValue(label: "2 月", value: 126, valueDescription: "NT$126"),
            BLBarChartValue(label: "3 月", value: 96, valueDescription: "NT$96"),
            BLBarChartValue(label: "4 月", value: 142, valueDescription: "NT$142"),
        ]

        // When
        let summary = makeDescriptor(data).summary(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(summary == "長條圖，共 4 個期間，最高 4 月 NT$142，最低 1 月 NT$82")
    }

    /// 驗證沒有資料時，英文 locale 下的無障礙摘要回傳英文無資料文字
    @Test
    func summary_英文環境沒有資料_回傳無資料文字() {
        // Given
        let data: [BLBarChartValue] = []

        // When
        let summary = makeDescriptor(data).summary(locale: AppLanguage.english.locale)

        // Then
        #expect(summary == "Bar chart, no data")
    }

    /// 驗證沒有資料時，正體中文 locale 下的無障礙摘要回傳中文無資料文字
    @Test
    func summary_正體中文環境沒有資料_回傳無資料文字() {
        // Given
        let data: [BLBarChartValue] = []

        // When
        let summary = makeDescriptor(data).summary(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(summary == "長條圖，目前沒有資料")
    }

    // spectra-scenario: chart-accessibility / A chart is navigable as a chart
    /// 驗證圖表描述帶有兩個座標軸的名稱、資料序列，以及依繪製順序排列的類別與數值
    ///
    /// - Throws: 取不到座標軸或資料序列時由 `#require` 丟出
    /// - Note: 資料點的類別與數值在 Swift 不公開，以 KVC 讀取
    @Test
    func makeChartDescriptor_多筆資料_描述含座標軸名稱資料序列與依序的數值() throws {
        // Given
        let descriptor = BLBarChart.ChartAccessibilityDescriptor(
            data: [
                BLBarChartValue(label: "1 月", value: 126, valueDescription: "NT$126"),
                BLBarChartValue(label: "2 月", value: 82, valueDescription: "NT$82"),
                BLBarChartValue(label: "3 月", value: 142, valueDescription: "NT$142"),
            ],
            axisXTitle: "月份",
            axisYTitle: "淨獲利",
            seriesName: "月份走勢"
        )

        // When
        let chartDescriptor = descriptor.makeChartDescriptor()

        // Then
        let categoryAxis = try #require(chartDescriptor.xAxis as? AXCategoricalDataAxisDescriptor)
        let valueAxis = try #require(chartDescriptor.yAxis)
        let series = try #require(chartDescriptor.series.first)
        #expect(categoryAxis.title == "月份")
        #expect(categoryAxis.categoryOrder == ["1 月", "2 月", "3 月"])
        #expect(valueAxis.title == "淨獲利")
        #expect(valueAxis.range == 82...142)
        #expect(chartDescriptor.series.count == 1)
        #expect(series.name == "月份走勢")
        #expect(
            series.dataPoints.map { $0.xValue.value(forKey: "category") as? String }
                == ["1 月", "2 月", "3 月"]
        )
        #expect(
            series.dataPoints.map { $0.yValue?.value(forKey: "number") as? Double }
                == [126, 82, 142]
        )
    }
}

// MARK: - Private Method

private extension BLBarChartTests {

    /// 建立只用來讀取摘要的描述，標題不影響摘要
    ///
    /// - Parameter data: 圖表的資料
    /// - Returns: 標題都是空字串的描述
    func makeDescriptor(
        _ data: [BLBarChartValue]
    ) -> BLBarChart.ChartAccessibilityDescriptor {
        BLBarChart.ChartAccessibilityDescriptor(
            data: data,
            axisXTitle: "",
            axisYTitle: "",
            seriesName: ""
        )
    }
}
