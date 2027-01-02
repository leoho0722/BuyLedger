//
//  OrderEditKeyboardDismissUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/20.
//

import XCTest

/// 訂單編輯表單收起與保留文字、數字鍵盤的 UI 測試
@MainActor
final class OrderEditKeyboardDismissUITests: BLUITestCase {

    /// 驗證新增訂單輸入客戶名稱並顯示文字鍵盤後，按 return 可收起鍵盤
    ///
    /// - Throws: 必要的 UI 操作或文字鍵盤未呈現時丟出 UITestError.stopped
    func testPressReturnInCustomerField_文字鍵盤顯示中_收起鍵盤() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.typeCustomerName("測試客戶")
        let keyboard = app.keyboards.firstMatch
        try requireCondition(keyboard.waitForExistence(timeout: 5), in: app, "輸入後鍵盤未呈現")

        // When
        try edit.pressReturnInCustomerField()

        // Then
        XCTAssertTrue(keyboard.waitForDisappearance(timeout: 5), "一般鍵盤的 return 應收起鍵盤")
    }

    /// 驗證實付金額顯示數字鍵盤或 Popover 時，點完成可收起鍵盤並保留輸入值
    ///
    /// - Throws: 必要的 UI 操作或數字鍵盤未呈現時丟出 UITestError.stopped
    func testDismissChargedAmountKeyboard_數字鍵盤顯示中_收起鍵盤() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.typeChargedAmount("123", shouldDismissKeyboard: false)
        try requireCondition(
            app.waitForNumericKeyboardPresentation(timeout: 5),
            in: app,
            "聚焦實付金額後數字鍵盤或 Popover 未呈現"
        )

        // When
        try edit.dismissChargedAmountKeyboard()

        // Then
        XCTAssertTrue(app.waitForNumericKeyboardDismissal(timeout: 5), "數字鍵盤與 Popover 應收起")
        XCTAssertEqual(edit.chargedAmountValue, "123", "收起鍵盤後實付金額應保留輸入值")
    }

    // spectra-scenario: keyboard-dismissal-paths / System text menu does not dismiss the keyboard
    /// 驗證客戶名稱的文字鍵盤顯示中，從系統文字選單全選再剪下後，欄位清空且鍵盤保留
    ///
    /// - Throws: 必要的 UI 操作、文字鍵盤或系統文字選單項目未呈現時丟出 UITestError.stopped
    func testTapTextMenuItem_文字鍵盤顯示中_全選後剪下清空欄位且鍵盤保留() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .lookupsOnly))
        let edit = try OrdersScreen(app: app).open().tapAddOrder()
        try edit.typeCustomerName("測試客戶")
        let keyboard = app.keyboards.firstMatch
        try requireCondition(keyboard.waitForExistence(timeout: 5), in: app, "輸入後鍵盤未呈現")
        try edit.openCustomerTextMenu()

        // When
        try edit.tapTextMenuItem("全選")
        try edit.tapTextMenuItem("剪下")

        // Then
        XCTAssertTrue(
            Polling().wait(timeout: 3) { edit.isCustomerFieldEmpty },
            "從系統文字選單剪下後客戶名稱欄應清空"
        )
        XCTAssertFalse(keyboard.waitForNonExistence(timeout: 2), "點系統文字選單項目後鍵盤不應收起")
    }

    // spectra-scenario: keyboard-dismissal-paths / Interactive controls are unaffected
    /// 驗證備註的文字鍵盤顯示中點照片刪除鈕後，照片移除，鍵盤與備註欄焦點保留
    ///
    /// - Throws: 必要的 UI 操作、文字鍵盤或照片未呈現時丟出 UITestError.stopped
    func testPhotoRemoved_備註鍵盤顯示中點刪除鈕_照片移除且鍵盤保留() throws {
        // Given
        // 帶滿張照片的種子訂單編號 (`photos` profile 的唯一訂單)
        let photoOrderID = "UITEST-PHT-001"
        let app = try launch(LaunchOptions(seed: .photos))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: photoOrderID).openEdit()
        try edit.focusNotesFromFirstLine()
        try edit.revealPhotoThumbnail(index: 0)
        let keyboard = app.keyboards.firstMatch
        try requireCondition(
            keyboard.exists && edit.notesField.hasKeyboardFocus,
            in: app,
            "捲到照片區後備註鍵盤應仍呈現"
        )
        try requireCondition(edit.photoThumbnail(index: 4).exists, in: app, "前置的種子訂單應有五張照片")

        // When
        try edit.tapPhotoDeleteButton(index: 0)

        // Then
        XCTAssertTrue(edit.photoThumbnail(index: 4).waitForDisappearance(), "點刪除鈕後照片應少一張")
        XCTAssertFalse(keyboard.waitForNonExistence(timeout: 2), "點刪除鈕後鍵盤不應收起")
        XCTAssertTrue(edit.notesField.hasKeyboardFocus, "點刪除鈕後備註欄應保留鍵盤焦點")
    }
}
