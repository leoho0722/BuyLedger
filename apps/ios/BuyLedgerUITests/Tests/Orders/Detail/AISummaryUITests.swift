//
//  AISummaryUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// AI 商品明細總結的提示、呈現與關閉 UI 測試
@MainActor
final class AISummaryUITests: BLUITestCase {

    // MARK: - Properties

    /// 驗證未開啟 AI 時點總結入口會呈現提示，按關閉後可返回原畫面
    ///
    /// - Throws: 必要的 UI 操作或提示未呈現時丟出 UITestError.stopped
    func testAiSummaryTapped_AI未開啟_顯示提示且可關閉() throws {
        // Given
        // AI 未開啟提示 alert 的關閉按鈕文字
        let aiDisabledCloseLabel = "關閉"
        let app = try launch(LaunchOptions(seed: .fullOrders))
        let orders = try OrdersScreen(app: app).open()

        // When
        try orders.tapAISummary()
        try requireCondition(app.alertPresented(), in: app, "未開啟 AI 時點總結入口，提示 alert 未呈現")
        try app.tapAlertButton(label: aiDisabledCloseLabel)

        // Then
        XCTAssertTrue(app.alertDismissed(), "點「關閉」後未開啟提示 alert 未收回")
    }

    // spectra-scenario: ui-test-launch-harness / Opening the AI summary in a UI test
    /// 驗證開啟 AI 時點總結入口會顯示替身的摘要，關閉後可返回原畫面
    ///
    /// - Throws: 必要的 UI 操作失敗、總結未就緒或沒有出現摘要文字時丟出 UITestError.stopped
    func testAiSummaryTapped_AI已開啟_顯示摘要且可關閉() throws {
        // Given
        // 摘要替身的第二段文字
        let expectedText = "本批訂單以 3C 配件為主，重點如下："
        let app = try launch(LaunchOptions(seed: .fullOrders, shouldUseAISummary: true))
        let orders = try OrdersScreen(app: app).open()

        // When
        let summary = try orders.openAISummary()
        try requireCondition(
            summary.summaryText(expectedText).waitForExistence(timeout: 10),
            in: app,
            "總結 sheet 沒有顯示替身的摘要"
        )
        try summary.tapClose()

        // Then
        XCTAssertTrue(summary.rootElement.waitForDisappearance(), "點關閉後總結 sheet 未收回")
    }
}
