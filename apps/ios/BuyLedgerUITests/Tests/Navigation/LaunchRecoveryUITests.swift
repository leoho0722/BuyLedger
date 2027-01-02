//
//  LaunchRecoveryUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 帳本打不開之後，移開它並改用新帳本的 UI 測試
@MainActor
final class LaunchRecoveryUITests: BLUITestCase {

    // MARK: - Properties

    /// 每次啟動使用的參考時間，UTC 是 2026 年 6 月 15 日中午
    private let referenceDate = Date(timeIntervalSince1970: 1_781_524_800)

    // MARK: - Tests

    // spectra-scenario: persistence-failure-recovery / Confirming the move
    // spectra-scenario: ui-test-launch-harness / A test that needs a damaged ledger
    /// 驗證確認改用新的帳本之後直接進入空白帳本，重新啟動也不再顯示阻擋畫面
    ///
    /// - Throws: 啟動、確認動作或導覽失敗時丟出測試錯誤
    func testConfirm_移開打不開的帳本_以空白帳本開始且重新啟動仍是空的() throws {
        // Given
        let app = try launchWithDamagedLedger()
        let block = LaunchBlockScreen(app: app)
        try requireCondition(block.waitUntilReady(), in: app, "帳本打不開時沒有顯示阻擋畫面")
        let visibleTabCount = AppNavigator(app: app).visibleRootTabCount(timeout: 0)

        // When
        try block.confirmMoveAside(message: "原本的訂單不會出現在新的帳本裡")
        try OrdersScreen(app: app).open()
        try assertEmptyState(BLAccessibilityID.Orders.listEmptyState, in: app)
        app.terminate()
        let relaunchedApp = try launch(makeOptions())
        try OrdersScreen(app: relaunchedApp).open()

        // Then
        XCTAssertEqual(visibleTabCount, 0)
        try assertEmptyState(BLAccessibilityID.Orders.listEmptyState, in: relaunchedApp)
        XCTAssertFalse(LaunchBlockScreen(app: relaunchedApp).isDisplayed)
    }
}

// MARK: - Private Method

private extension LaunchRecoveryUITests {

    /// 建立保留上次啟動檔案的啟動選項
    ///
    /// - Returns: 啟動選項
    func makeOptions() -> LaunchOptions {
        LaunchOptions(
            seed: .minimalOrders,
            referenceDate: referenceDate,
            language: .traditionalChinese,
            persistenceMode: .persistent
        )
    }

    /// 建立有訂單的帳本，結束後弄壞它再啟動
    ///
    /// - Returns: 帳本打不開的 App
    /// - Throws: 啟動失敗或第一次啟動沒有訂單時丟出測試錯誤
    func launchWithDamagedLedger() throws(UITestError) -> XCUIApplication {
        var options = makeOptions()
        options.shouldResetPersistentStore = true
        let firstApp = try launch(options)
        let orders = try OrdersScreen(app: firstApp).open()
        try requireCondition(
            orders.hasOrder(orderID: "UITEST-MIN-001", timeout: 10),
            in: firstApp,
            "第一次啟動沒有種子訂單"
        )
        firstApp.terminate()

        options.shouldResetPersistentStore = false
        options.shouldDamageSharedDatabase = true
        return try launch(options)
    }
}
