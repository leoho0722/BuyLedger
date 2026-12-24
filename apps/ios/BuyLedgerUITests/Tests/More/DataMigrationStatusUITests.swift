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
