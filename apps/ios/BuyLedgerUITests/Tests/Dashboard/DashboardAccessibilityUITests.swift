//
//  DashboardAccessibilityUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

import XCTest

/// 總覽提供給輔助技術內容的 UI 測試
@MainActor
final class DashboardAccessibilityUITests: BLUITestCase {

    // spectra-scenario: system-component-preference / Hand-built progress bar is replaced by the system progress view
    // spectra-scenario: system-component-preference / Progress view announces its value
    /// 驗證本月獲利達月目標一半時，月目標進度條是系統進度指示器，且朗讀值為 50%
    ///
    /// - Throws: 總覽頁未就緒或月目標未顯示時丟出測試錯誤
    func testOpen_本月獲利達月目標一半_進度指示器朗讀百分之五十() throws {
        // Given
        // 種子的本月淨獲利為 11,390，目標設為兩倍
        let app = try launch(LaunchOptions(seed: .insightsRange, monthlyProfitGoalTWD: 22_780))

        // When
        let dashboard = try DashboardScreen(app: app).open()
        try requireCondition(
            dashboard.hasMonthlyGoal("$22,780"),
            in: app,
            "總覽沒有顯示指定的月目標 $22,780"
        )

        // Then
        let progress = dashboard.goalProgressIndicator
        XCTAssertTrue(progress.waitForExistence(timeout: 10), "月目標進度條應以系統進度指示器呈現")
        XCTAssertEqual(progress.value as? String, "50%", "進度指示器應朗讀目前的達成比例")
    }

    // spectra-scenario: chart-accessibility / Existing announcements are unchanged
    /// 驗證總覽的淨獲利走勢圖仍朗讀整體摘要
    ///
    /// - Throws: 總覽頁未就緒時丟出測試錯誤
    func testOpen_淨獲利走勢圖_朗讀整體摘要() throws {
        // Given
        let summary = "月獲利走勢圖，共 12 個月，整體上升，最低 $2,788，最高 $11,390"
        let app = try launch(LaunchOptions(seed: .insightsRange))

        // When
        try DashboardScreen(app: app).open()

        // Then
        XCTAssertTrue(app.hasChartSummary(summary, timeout: 10), "走勢圖應朗讀整體摘要「\(summary)」")
    }
}
