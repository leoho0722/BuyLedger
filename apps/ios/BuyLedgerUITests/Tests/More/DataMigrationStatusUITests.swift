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

    // spectra-scenario: ui-test-launch-harness / A migration UI test launch
    // spectra-scenario: migration-diagnostics / After a completed import
    /// 驗證啟動時已完成匯入，從設定頁進入狀態頁看到已完成、完成時間與兩邊相同的訂單筆數
    ///
    /// - Throws: 啟動、導覽或捲動失敗時丟出測試錯誤
    func testOpenDataMigration_啟動時已匯入_顯示已完成與相同筆數() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders, migration: .completed))
        let settings = try SettingsScreen(app: app).open()

        // When
        let status = try settings.openDataMigration()
        let modeText = status.modeText
        let completionTimeText = status.completionTimeText
        try status.revealCount(of: "order")

        // Then
        XCTAssertEqual(modeText, "已完成")
        XCTAssertNotEqual(try XCTUnwrap(completionTimeText), "—")
        XCTAssertEqual(status.countText(of: "order"), "現有資料 3，共用資料庫 3")
        XCTAssertFalse(status.hasRecheckButton)
    }

    // spectra-scenario: ui-test-launch-harness / Saving an order in a migration UI test launch
    /// 驗證啟動時已完成匯入，新增並儲存一筆訂單後，狀態頁的寫入次數由 0 變成 1
    ///
    /// - Throws: 啟動、導覽、填寫表單或儲存失敗時丟出測試錯誤
    func testSaveOrder_啟動時已匯入_寫入次數加一() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders, migration: .completed))
        let settings = try SettingsScreen(app: app).open()
        let initialWriteCount = try settings.openDataMigration().writeCountText
        try app.tapUniqueNativeBackButton()
        try settings.requireReady()
        try settings.goBack()
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        // 先填數字欄，避免鍵盤影響後續欄位
        try edit.typeChargedAmount("4200")
        try edit.typeCustomerName("測試客戶")
        try edit.openSourcePicker().selectOption("蝦皮")
        try edit.openCategoryPicker().selectOption("美妝")

        // When
        try edit.tapSave()

        // Then
        XCTAssertEqual(initialWriteCount, "0")
        XCTAssertTrue(edit.rootElement.waitForDisappearance(), "儲存後編輯表單未關閉")
        let status = try SettingsScreen(app: app).open().openDataMigration()
        XCTAssertTrue(
            Polling.wait(timeout: 10) { status.writeCountText == "1" },
            "儲存訂單後寫入次數為 \(status.writeCountText ?? "無")"
        )
    }

    // spectra-scenario: ui-test-launch-harness / A default UI test launch does not import
    // spectra-scenario: migration-diagnostics / Before any import
    /// 驗證預設啟動不匯入，狀態頁顯示尚未開始，沒有完成時間與筆數
    ///
    /// - Throws: 啟動或導覽失敗時丟出測試錯誤
    func testOpenDataMigration_預設啟動_顯示尚未開始且沒有筆數() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let settings = try SettingsScreen(app: app).open()

        // When
        let status = try settings.openDataMigration()

        // Then
        XCTAssertEqual(status.modeText, "尚未開始")
        XCTAssertEqual(status.completionTimeText, "—")
        XCTAssertNil(status.countText(of: "order"))
    }

    // spectra-scenario: ui-test-launch-harness / Migration files do not survive a relaunch
    /// 驗證完成匯入後以預設參數重新啟動，狀態回到尚未開始
    ///
    /// - Throws: 啟動或導覽失敗時丟出測試錯誤
    func testOpenDataMigration_匯入後重新啟動_不保留上次的遷移檔案() throws {
        // Given
        let importedApp = try launch(LaunchOptions(seed: .minimalOrders, migration: .completed))
        let importedStatus = try SettingsScreen(app: importedApp).open().openDataMigration()
        let importedModeText = importedStatus.modeText
        importedApp.terminate()

        // When
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let status = try SettingsScreen(app: app).open().openDataMigration()

        // Then
        XCTAssertEqual(importedModeText, "已完成")
        XCTAssertEqual(status.modeText, "尚未開始")
        XCTAssertNil(status.countText(of: "order"))
    }
}
