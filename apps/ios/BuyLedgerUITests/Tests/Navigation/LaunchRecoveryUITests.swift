//
//  LaunchRecoveryUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 共用資料庫打不開之後，移開它並選擇怎麼開始的 UI 測試
@MainActor
final class LaunchRecoveryUITests: BLUITestCase {

    // MARK: - Properties

    /// 每次啟動使用的參考時間，UTC 是 2026 年 6 月 15 日中午
    private let referenceDate = Date(timeIntervalSince1970: 1_781_524_800)

    // MARK: - Tests

    // spectra-scenario: primary-store-switch / Moving aside after confirmation
    // spectra-scenario: primary-store-switch / Importing the legacy store again
    /// 驗證移開打不開的共用資料庫之後，復原畫面寫出舊資料的日期，再匯入一次後看得到訂單
    ///
    /// - Throws: 啟動、確認動作或導覽失敗時丟出測試錯誤
    func testConfirm_移開共用資料庫後從舊資料重新匯入_看得到訂單() throws {
        // Given
        let app = try launchWithDamagedSharedDatabase()
        let block = LaunchBlockScreen(app: app)
        try requireCondition(block.waitUntilReady(), in: app, "共用資料庫打不開時沒有顯示阻擋畫面")
        let visibleTabCount = AppNavigator(app: app).visibleRootTabCount(timeout: 0)

        // When
        try block.confirm(.moveAside, message: "但這份帳本裡較新的訂單可能不會出現")
        let importTitle = block.waitForTitle(of: .importRetired)
        try block.confirm(.importRetired, message: "舊資料只到 2026年6月15日為止")
        let orders = try OrdersScreen(app: app).open()

        // Then
        XCTAssertEqual(visibleTabCount, 0)
        XCTAssertEqual(importTitle, "從舊資料重新匯入 (資料截至 2026年6月15日)")
        XCTAssertTrue(orders.hasOrder(orderID: "UITEST-MIN-001", timeout: 10))
    }

    // spectra-scenario: primary-store-switch / Starting with an empty ledger
    /// 驗證移開打不開的共用資料庫之後選擇以空白帳本開始，沒有任何訂單，重新啟動也直接進入帳本
    ///
    /// - Throws: 啟動、確認動作或導覽失敗時丟出測試錯誤
    func testConfirm_移開共用資料庫後以空白帳本開始_重新啟動仍是空的() throws {
        // Given
        let app = try launchWithDamagedSharedDatabase()
        let block = LaunchBlockScreen(app: app)
        try requireCondition(block.waitUntilReady(), in: app, "共用資料庫打不開時沒有顯示阻擋畫面")

        // When
        try block.confirm(.moveAside, message: "但這份帳本裡較新的訂單可能不會出現")
        try block.confirm(.startEmpty, message: "帳本會從空白開始")
        try OrdersScreen(app: app).open()
        try assertEmptyState(BLAccessibilityID.Orders.listEmptyState, in: app)
        app.terminate()
        let relaunchedApp = try launch(makeOptions())
        try OrdersScreen(app: relaunchedApp).open()

        // Then
        try assertEmptyState(BLAccessibilityID.Orders.listEmptyState, in: relaunchedApp)
        XCTAssertFalse(LaunchBlockScreen(app: relaunchedApp).isDisplayed)
    }
}

// MARK: - Private Method

private extension LaunchRecoveryUITests {

    /// 建立保留上次啟動檔案的啟動選項，種子經過匯入與切換
    ///
    /// - Returns: 啟動選項
    func makeOptions() -> LaunchOptions {
        LaunchOptions(
            seed: .minimalOrders,
            referenceDate: referenceDate,
            language: .traditionalChinese,
            persistenceMode: .persistent,
            migration: .switched
        )
    }

    /// 匯入並切換一次，結束後弄壞共用資料庫再啟動
    ///
    /// - Returns: 共用資料庫打不開的 App
    /// - Throws: 啟動失敗或第一次啟動沒有訂單時丟出測試錯誤
    func launchWithDamagedSharedDatabase() throws(UITestError) -> XCUIApplication {
        var options = makeOptions()
        options.shouldResetPersistentStore = true
        let firstApp = try launch(options)
        let orders = try OrdersScreen(app: firstApp).open()
        try requireCondition(
            orders.hasOrder(orderID: "UITEST-MIN-001", timeout: 10),
            in: firstApp,
            "第一次啟動沒有匯入種子訂單"
        )
        firstApp.terminate()

        options.shouldResetPersistentStore = false
        options.shouldDamageSharedDatabase = true
        return try launch(options)
    }
}
