//
//  OrderEditZhuyinInputUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 訂單編輯的文字欄由共用 Store 保存時，在系統的注音鍵盤逐鍵組字的 UI 測試
@MainActor
final class OrderEditZhuyinInputUITests: BLUITestCase {

    // spectra-scenario: shared-presentation-store / Composing Zhuyin text
    /// 驗證在備註尾端逐鍵組字並選字後，原有文字保留，游標停在選定的字之後，存檔重開後是相同的文字
    ///
    /// - Throws: UI 操作失敗時丟出 UITestError.stopped，系統未提供注音按鍵時丟出 XCTSkip
    func testFocusFromLeft_備註尾端逐鍵注音組字_存檔重開保留原文與候選字() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: "UITEST-MIN-001").openEdit()
        try edit.dismissCustomerKeyboard()
        try edit.focusFromLeft(edit.notesField, isSwipingUp: true)
        try app.skipUnlessZhuyinKeysAvailable()
        edit.notesField.typeText("已付訂金")

        // When
        try app.composeZhuyinCandidate()
        edit.notesField.typeText("X")
        _ = Polling().wait(timeout: 3) {
            edit.notesValue == "已付訂金小X"
        }
        let typedNotes = edit.notesValue
        try edit.tapSave()
        try requireCondition(
            edit.rootElement.waitForDisappearance(timeout: 10),
            in: app,
            "儲存訂單後編輯表單未關閉"
        )
        let detail = OrderDetailScreen(app: app)
        try requireCondition(detail.waitUntilReady(), in: app, "儲存訂單後詳情頁未就緒")
        let reopened = try detail.openEdit()
        try reopened.dismissCustomerKeyboard()
        try reopened.focusFromLeft(reopened.notesField, isSwipingUp: true)

        // Then
        XCTAssertEqual(typedNotes, "已付訂金小X", "候選字應接在原有文字之後，游標停在候選字之後")
        XCTAssertEqual(reopened.notesValue, "已付訂金小X", "存檔的備註應是欄位顯示的文字")
    }

    // spectra-scenario: shared-presentation-store / Composing Zhuyin text
    /// 驗證游標不在尾端時逐鍵組字並選字，文字插入在游標處，游標停在選定的字之後而不是跳到尾端
    ///
    /// - Throws: UI 操作失敗時丟出 UITestError.stopped，系統未提供注音按鍵時丟出 XCTSkip
    func testFocusCustomerFromLeft_游標不在尾端時注音組字_插入在游標處() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: "UITEST-MIN-001").openEdit()
        try edit.focusCustomerFromLeft()
        // 取得焦點時游標在尾端，再點一次才移到左側
        try edit.customerField.tapLeftToFocus(in: app, dx: 0.01)
        try app.skipUnlessZhuyinKeysAvailable()

        // When
        try app.composeZhuyinCandidate()
        edit.customerField.typeText("X")

        // Then
        _ = Polling().wait(timeout: 3) {
            edit.customerValue?.contains("小X") == true
        }
        let customer = edit.customerValue ?? ""
        XCTAssertTrue(customer.contains("小X"), "游標應停在候選字之後，實際值：\(customer)")
        XCTAssertFalse(customer.hasSuffix("小X"), "候選字應插入在游標處而不是尾端，實際值：\(customer)")
        XCTAssertEqual(
            customer.replacingOccurrences(of: "小X", with: ""),
            "林書宇",
            "原有文字應完整保留"
        )
    }

    /// 驗證逐鍵輸入注音並點選候選字時，既有姓名保留且組字結果接在尾端
    ///
    /// - Throws: UI 操作失敗時丟出 UITestError.stopped，系統未提供注音按鍵時丟出 XCTSkip
    func testFocusCustomerFromLeft_逐鍵注音組字_保留原文並追加候選字() throws {
        // Given
        let app = try launch(LaunchOptions(seed: .minimalOrders))
        let edit = try OrdersScreen(app: app).open().tapOrder(orderID: "UITEST-MIN-001").openEdit()
        try edit.focusCustomerFromLeft()
        try app.skipUnlessZhuyinKeysAvailable()

        // When
        try app.composeZhuyinCandidate()

        // Then
        _ = Polling().wait(timeout: 3) {
            edit.customerValue == "林書宇小"
        }
        XCTAssertEqual(edit.customerValue, "林書宇小", "注音組字完成後應保留姓名並追加候選字")
    }
}
