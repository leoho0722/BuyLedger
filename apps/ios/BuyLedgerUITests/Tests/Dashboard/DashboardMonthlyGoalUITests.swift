//
//  DashboardMonthlyGoalUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 總覽月目標跟隨設定頁的修改，並在重新啟動後回到預設值的 UI 測試
@MainActor
final class DashboardMonthlyGoalUITests: BLUITestCase {

    // spectra-scenario: app-settings / A settings write reaches every screen
    // spectra-scenario: app-settings / A settings write reaches every screen / changing the monthly goal
    // spectra-scenario: shared-presentation-store / Changing the monthly goal on the settings screen
    /// 驗證在設定頁改過月目標、總覽顯示新目標之後，以沒有指定月目標的參數重新啟動，總覽顯示預設的月目標
    ///
    /// - Throws: 設定頁或總覽未就緒、總覽沒有先顯示修改後的月目標時丟出測試錯誤
    /// - Note: 總覽的月目標由共用模組讀取，設定頁寫入的值不可以留到下一次啟動
    func testLaunch_改過月目標後以重設的參數啟動_總覽顯示預設月目標() throws {
        // Given
        let options = LaunchOptions(seed: .minimalOrders)
        let first = try launch(options)
        let settings = try SettingsScreen(app: first).open()
        try settings.replaceMonthlyGoal("90000")
        try settings.dismissMonthlyGoalKeyboard()
        let firstDashboard = try DashboardScreen(app: first).open()
        try requireCondition(
            firstDashboard.hasMonthlyGoal("$90,000"),
            in: first,
            "在設定頁改月目標後，總覽沒有顯示 $90,000"
        )

        // When
        first.terminate()
        let second = try launch(options)
        let dashboard = DashboardScreen(app: second)
        try requireCondition(dashboard.waitUntilReady(), in: second, "重新啟動後總覽頁未就緒")

        // Then
        XCTAssertTrue(dashboard.hasMonthlyGoal("$80,000"), "重新啟動後總覽沒有顯示預設的月目標 $80,000")
    }
}
