//
//  SettingsPreferenceUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 設定頁開關寫入偏好的 UI 測試
@MainActor
final class SettingsPreferenceUITests: BLUITestCase {

    /// 驗證切換 AI 摘要的開關後值改變，離開設定頁再回來仍是新值
    ///
    /// - Throws: 設定頁未就緒、開關沒有值或點擊後沒有改變時丟出測試錯誤
    func testAiSummaryToggled_切換後離開再返回_保留新的值() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .empty))
        let settings = try SettingsScreen(app: app).open()
        let initialValue = try requireValue(settings.aiSummaryValue(), in: app, "AI 摘要的開關沒有值")

        // When
        let toggledValue = try settings.toggleAISummary()
        try settings.leave(from: moreLayout(in: app))
        try settings.open()

        // Then
        XCTAssertNotEqual(toggledValue, initialValue)
        XCTAssertEqual(settings.aiSummaryValue(), toggledValue, "重新進入設定頁後應保留切換後的值")
    }
}
