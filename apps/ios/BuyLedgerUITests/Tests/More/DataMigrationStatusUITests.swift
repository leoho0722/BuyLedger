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

    // spectra-scenario: ui-test-launch-harness / Seeded orders appear with the shared database as primary
    // spectra-scenario: migration-diagnostics / After a clean switch
    /// 驗證預設啟動已切換到共用資料庫，訂單清單看得到種子訂單，狀態頁顯示使用中的資料庫、切換時間、
    /// 寫回進行中、可以換回與兩邊相同的訂單筆數
    ///
    /// - Throws: 啟動、導覽或捲動失敗時丟出測試錯誤
    func testOpenDataMigration_預設啟動_顯示已切換到共用資料庫() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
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
        let hasRecheckButton = status.hasRecheckButton
        try status.revealCount(of: "order")

        // Then
        XCTAssertEqual(modeText, "已完成")
        XCTAssertEqual(primaryStoreText, "共用資料庫")
        XCTAssertNotEqual(try XCTUnwrap(switchTimeText), "—")
        XCTAssertEqual(writeBackText, "進行中")
        XCTAssertEqual(rollbackText, "可以")
        XCTAssertFalse(hasRecheckButton)
        XCTAssertEqual(status.countText(of: "order"), "原本的資料庫 3，共用資料庫 3")
    }

    // spectra-scenario: ui-test-launch-harness / A test that needs the state before the switch
    /// 驗證停在切換前的啟動已完成匯入，仍使用原本的資料庫，還沒有寫入，兩邊的訂單筆數相同
    ///
    /// - Throws: 啟動、導覽或捲動失敗時丟出測試錯誤
    func testOpenDataMigration_停在切換前_顯示已完成與原本的資料庫() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders, migration: .notSwitched))
        let settings = try SettingsScreen(app: app).open()

        // When
        let status = try settings.openDataMigration()
        let modeText = status.modeText
        let primaryStoreText = status.primaryStoreText
        let completionTimeText = status.completionTimeText
        let writeCountText = status.writeCountText
        try status.revealCount(of: "order")

        // Then
        XCTAssertEqual(modeText, "已完成")
        XCTAssertEqual(primaryStoreText, "原本的資料庫")
        XCTAssertNotEqual(try XCTUnwrap(completionTimeText), "—")
        XCTAssertEqual(writeCountText, "0")
        XCTAssertEqual(status.countText(of: "order"), "原本的資料庫 3，共用資料庫 3")
        XCTAssertFalse(status.hasRecheckButton)
    }

    // spectra-scenario: ui-test-launch-harness / Saving an order in a UI test launch
    /// 驗證切換到共用資料庫之後，新增並儲存一筆訂單會寫回一次，狀態頁的寫入次數為 1
    ///
    /// - Throws: 啟動、導覽、填寫表單或儲存失敗時丟出測試錯誤
    func testSaveOrder_預設啟動_寫入次數加一() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        // 先填數字欄，避免鍵盤影響後續欄位
        try edit.typeChargedAmount("4200")
        try edit.typeCustomerName("測試客戶")
        try edit.openSourcePicker().selectOption("蝦皮")
        try edit.openCategoryPicker().selectOption("美妝")

        // When
        try edit.tapSave()

        // Then
        XCTAssertTrue(edit.rootElement.waitForDisappearance(), "儲存後編輯表單未關閉")
        let status = try SettingsScreen(app: app).open().openDataMigration()
        try status.revealWriteCount()
        XCTAssertTrue(
            Polling.wait(timeout: 10) { status.writeCountText == "1" },
            "儲存訂單後寫入次數為 \(status.writeCountText ?? "無")"
        )
    }

    // spectra-scenario: ui-test-launch-harness / A launch without migration does not import
    // spectra-scenario: migration-diagnostics / Before any import
    /// 驗證要求不匯入的啟動，狀態頁顯示尚未開始，沒有完成時間與筆數
    ///
    /// - Throws: 啟動或導覽失敗時丟出測試錯誤
    func testOpenDataMigration_要求不匯入_顯示尚未開始且沒有筆數() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders, migration: .disabled))
        let settings = try SettingsScreen(app: app).open()

        // When
        let status = try settings.openDataMigration()

        // Then
        XCTAssertEqual(status.modeText, "尚未開始")
        XCTAssertEqual(status.completionTimeText, "—")
        XCTAssertNil(status.countText(of: "order"))
    }

    // spectra-scenario: ui-test-launch-harness / Migration files do not survive a relaunch
    /// 驗證切換後以不匯入的參數重新啟動，狀態回到尚未開始
    ///
    /// - Throws: 啟動或導覽失敗時丟出測試錯誤
    func testOpenDataMigration_切換後重新啟動_不保留上次的遷移檔案() throws {
        // Given
        let switchedApp = try launch(LaunchOptions(seed: .minimalOrders))
        let switchedStatus = try SettingsScreen(app: switchedApp).open().openDataMigration()
        let switchedStoreText = switchedStatus.primaryStoreText
        switchedApp.terminate()

        // When
        let app = try launch(LaunchOptions(seed: .minimalOrders, migration: .disabled))
        let status = try SettingsScreen(app: app).open().openDataMigration()

        // Then
        XCTAssertEqual(switchedStoreText, "共用資料庫")
        XCTAssertEqual(status.modeText, "尚未開始")
        XCTAssertNil(status.countText(of: "order"))
    }
}
