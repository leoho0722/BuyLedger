//
//  InsightsChartAccessibilityUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

import XCTest

/// 分析頁圖表提供給輔助技術的整體摘要與逐點朗讀 UI 測試
@MainActor
final class InsightsChartAccessibilityUITests: BLUITestCase {

    // spectra-scenario: chart-accessibility / Existing announcements are unchanged
    /// 驗證分析頁的長條圖與圈狀圖仍朗讀整體摘要，以及每個資料點的名稱和值
    ///
    /// - Throws: 分析頁未就緒、期間無法切換或圈狀圖無法捲入可視範圍時丟出測試錯誤
    func testSelectRange_六個月的長條圖與圈狀圖_朗讀摘要與逐點名稱數值() throws {
        // Given
        let trendSummary = "長條圖，共 6 個期間，最高 2026/04 $11,390，最低 2025/11 $7,480"
        let trendPoints: [(name: String, value: String)] = [
            ("2025/11", "$7,480"),
            ("2025/12", "$8,262"),
            ("2026/01", "$9,044"),
            ("2026/02", "$9,826"),
            ("2026/03", "$10,608"),
            ("2026/04", "$11,390"),
        ]
        let costSummary = "圈狀圖，共 4 個類別，占比最高為 商品金額 $136,800"
        let costPoints: [(name: String, value: String)] = [
            ("商品金額", "$136,800"),
            ("國內運費", "$720"),
            ("國際運費", "$3,360"),
            ("刷卡手續費", "$2,052"),
        ]
        let app = try launch(LaunchOptions(seed: .insightsRange))
        let insights = try InsightsScreen(app: app).open()

        // When
        try insights.selectRange("sixMonths")
        let missingTrendPoints = trendPoints.filter {
            !app.hasChartPoint(name: $0.name, value: $0.value)
        }
        let hasTrendSummary = app.hasChartSummary(trendSummary)
        try insights.revealCostDonut()
        let missingCostPoints = costPoints.filter {
            !app.hasChartPoint(name: $0.name, value: $0.value)
        }
        let hasCostSummary = app.hasChartSummary(costSummary)

        // Then
        XCTAssertTrue(hasTrendSummary, "長條圖應朗讀整體摘要「\(trendSummary)」")
        XCTAssertEqual(missingTrendPoints.map(\.name), [], "長條圖每段期間應朗讀名稱與金額")
        XCTAssertTrue(hasCostSummary, "圈狀圖應朗讀整體摘要「\(costSummary)」")
        XCTAssertEqual(missingCostPoints.map(\.name), [], "圈狀圖每個區段應朗讀名稱與金額")
    }
}
