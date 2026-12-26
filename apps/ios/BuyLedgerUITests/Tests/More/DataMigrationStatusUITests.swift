//
//  DataMigrationStatusUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/24.
//

import XCTest

/// 資料遷移狀態頁的 UI 測試
@MainActor
final class DataMigrationStatusUITests: BLUITestCase {

    // spectra-scenario: ui-test-launch-harness / A default UI test launch
    // spectra-scenario: ui-test-launch-harness / Seeded orders appear with the shared database as primary
    /// 驗證沒有指定資料遷移的啟動直接使用共用資料庫，訂單清單看得到種子訂單，原本的資料庫沒有任何訂單
    ///
    /// - Throws: 啟動、導覽或捲動失敗時丟出測試錯誤
    func testOpenDataMigration_預設啟動_種子只在共用資料庫() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let orders = try OrdersScreen(app: app).open()
        XCTAssertTrue(orders.orderRow(orderID: "UITEST-MIN-001").waitForExistence(timeout: 10))
        let settings = try SettingsScreen(app: app).open()

        // When
        let status = try settings.openDataMigration()
        let modeText = status.modeText
        let primaryStoreText = status.primaryStoreText
        try status.revealCount(of: "order")

        // Then
        XCTAssertEqual(modeText, "已完成")
        XCTAssertEqual(primaryStoreText, "新資料庫")
        XCTAssertEqual(status.countText(of: "order"), "原本的資料庫 0，新資料庫 3")
    }

    // spectra-scenario: ui-test-launch-harness / A migration scenario
    // spectra-scenario: migration-diagnostics / After a clean switch
    /// 驗證匯入並切換的啟動看得到種子訂單，狀態頁顯示使用中的資料庫、完成與切換的時間、
    /// 寫回進行中、可以換回與兩邊相同的訂單筆數
    ///
    /// - Throws: 啟動、導覽或捲動失敗時丟出測試錯誤
    func testOpenDataMigration_匯入並切換的啟動_顯示已切換到共用資料庫() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders, migration: .switched))
        let orders = try OrdersScreen(app: app).open()
        XCTAssertTrue(orders.orderRow(orderID: "UITEST-MIN-001").waitForExistence(timeout: 10))
        let settings = try SettingsScreen(app: app).open()

        // When
        let status = try settings.openDataMigration()
        let modeText = status.modeText
        let primaryStoreText = status.primaryStoreText
        let switchTimeText = status.switchTimeText
        let writeBackText = status.writeBackText
        let rollbackText = status.rollbackText
        let completionTimeText = status.completionTimeText
        let hasRecheckButton = status.hasRecheckButton
        try status.revealCount(of: "order")

        // Then
        XCTAssertEqual(modeText, "已完成")
        XCTAssertEqual(primaryStoreText, "新資料庫")
        XCTAssertNotEqual(try XCTUnwrap(completionTimeText), "—")
        XCTAssertNotEqual(try XCTUnwrap(switchTimeText), "—")
        XCTAssertEqual(writeBackText, "進行中")
        XCTAssertEqual(rollbackText, "可以")
        XCTAssertFalse(hasRecheckButton)
        XCTAssertEqual(status.countText(of: "order"), "原本的資料庫 3，新資料庫 3")
    }

    // spectra-scenario: honest-state-feedback / Launch failure is distinguished from screen load failure / failure scope resolution
    // spectra-scenario: ui-test-launch-harness / A test that needs an aborted switch
    /// 驗證空間不足而沒有切換時顯示阻擋畫面，沒有任何帳本分頁，狀態頁入口打得開並顯示相同的原因
    ///
    /// - Throws: 啟動或打開狀態頁失敗時丟出測試錯誤
    func testLaunch_要求切換中止_顯示阻擋畫面且狀態頁打得開() throws {
        // Given
        let reason = "儲存空間不足，資料遷移沒有完成。請清出空間後重試。"
        let app = try launch(
            LaunchOptions(
                seed: .minimalOrders,
                shouldResetPersistentStore: true,
                migration: .notSwitched
            )
        )
        let block = LaunchBlockScreen(app: app)
        try requireCondition(block.waitUntilReady(), in: app, "切換中止後沒有顯示阻擋畫面")
        let blockTexts = block.texts
        let hasRetryButton = block.hasRetryButton
        let navigator = AppNavigator(app: app)
        let visibleTabCount = navigator.visibleRootTabCount(timeout: 0)
        let isSidebarMarkerVisible = navigator.isSidebarMarkerVisible
        let isDashboardDisplayed = RootNavigationScreen(app: app).isDisplayed

        // When
        let status = try block.openMigrationStatus()

        // Then
        XCTAssertTrue(blockTexts.contains("資料遷移沒有完成"), "阻擋畫面的文字為 \(blockTexts)")
        XCTAssertTrue(blockTexts.contains(reason), "阻擋畫面的文字為 \(blockTexts)")
        XCTAssertTrue(hasRetryButton)
        XCTAssertEqual(visibleTabCount, 0)
        XCTAssertFalse(isSidebarMarkerVisible)
        XCTAssertFalse(isDashboardDisplayed)
        XCTAssertTrue(
            Polling.wait(timeout: 10) { status.attentionText == reason },
            "狀態頁的原因為 \(status.attentionText ?? "無")"
        )
    }

    // spectra-scenario: ui-test-launch-harness / Saving an order in a UI test launch
    /// 驗證以共用資料庫為主時，新增並儲存一筆訂單會寫回一次，狀態頁的寫入次數為 1
    ///
    /// - Throws: 啟動、導覽、填寫表單或儲存失敗時丟出測試錯誤
    func testSaveOrder_預設啟動_寫入次數加一() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))

        // When
        try createOrder(customerName: "測試客戶", in: app)

        // Then
        let status = try SettingsScreen(app: app).open().openDataMigration()
        try status.revealWriteCount()
        XCTAssertTrue(
            Polling.wait(timeout: 10) { status.writeCountText == "1" },
            "儲存訂單後寫入次數為 \(status.writeCountText ?? "無")"
        )
    }

    // spectra-scenario: ui-test-launch-harness / Migration files do not survive a relaunch
    // spectra-scenario: ui-test-launch-harness / Data created in one launch does not survive
    /// 驗證新增過訂單的啟動，以相同種子重新啟動後只剩種子訂單，寫入次數也重新計算
    ///
    /// - Throws: 啟動、導覽、填寫表單或儲存失敗時丟出測試錯誤
    func testLaunch_新增訂單後以相同種子重新啟動_不保留上次的遷移檔案() throws {
        // Given
        let customerName = "測試客戶"
        let options = LaunchOptions(seed: .minimalOrders)
        let firstApp = try launch(options)
        try createOrder(customerName: customerName, in: firstApp)
        try requireCondition(
            OrdersScreen(app: firstApp).orderRow(customerName: customerName)
                .waitForExistence(timeout: 10),
            in: firstApp,
            "儲存後訂單清單沒有新增的訂單"
        )
        firstApp.terminate()

        // When
        let app = try launch(options)
        let orders = try OrdersScreen(app: app).open()
        let hasSeededOrder = orders.orderRow(orderID: "UITEST-MIN-001")
            .waitForExistence(timeout: 10)
        let hasSavedOrder = orders.orderRow(customerName: customerName).exists
        let status = try SettingsScreen(app: app).open().openDataMigration()
        try status.revealWriteCount()

        // Then
        XCTAssertTrue(hasSeededOrder)
        XCTAssertFalse(hasSavedOrder)
        XCTAssertEqual(status.writeCountText, "0")
    }
}

// MARK: - Private Method

private extension DataMigrationStatusUITests {

    /// 新增並儲存一筆訂單，等編輯表單關閉
    ///
    /// - Parameters:
    ///   - customerName: 客戶姓名
    ///   - app: 受測 App
    /// - Throws: 導覽、填寫表單或儲存失敗時丟出測試錯誤
    func createOrder(customerName: String, in app: XCUIApplication) throws(UITestError) {
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        // 先填數字欄，避免鍵盤影響後續欄位
        try edit.typeChargedAmount("4200")
        try edit.typeCustomerName(customerName)
        try edit.openSourcePicker().selectOption("蝦皮")
        try edit.openCategoryPicker().selectOption("美妝")
        try edit.tapSave()
        try requireCondition(
            edit.rootElement.waitForDisappearance(),
            in: app,
            "儲存後編輯表單未關閉"
        )
    }
}
