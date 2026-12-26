//
//  SyntheticOrderListUITests.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 文字與數值由共用 Store 保存時，在真的鍵盤上輸入的 UI 測試
@MainActor
final class SyntheticOrderListUITests: BLUITestCase {

    // spectra-scenario: shared-presentation-store / Composing Zhuyin text
    /// 驗證在自由文字欄尾端逐鍵組字並選字後，原有文字保留，游標停在選定的字之後，Store 收到相同的文字
    ///
    /// - Throws: UI 操作失敗時丟出 UITestError.stopped，系統未提供注音按鍵時丟出 XCTSkip
    func testFocusNoteFromLeft_尾端逐鍵注音組字_保留原文並接在尾端() throws {
        // Given
        let app = try launch(LaunchOptions(shouldShowSyntheticOrderList: true))
        let screen = SyntheticOrderListScreen(app: app)
        try screen.requireReady()
        try requireCondition(screen.noteValue == "已付訂金", in: app, "輸入前自由文字欄應是「已付訂金」")
        try screen.focusNoteFromLeft()
        try requireZhuyinKeys(in: app)

        // When
        try composeCandidate(in: app)
        screen.noteField.typeText("X")
        _ = Polling.wait(timeout: 3) {
            screen.noteValue == "已付訂金小X"
        }
        let typedNote = screen.noteValue
        try screen.tapSave()

        // Then
        XCTAssertEqual(typedNote, "已付訂金小X", "候選字應接在原有文字之後，游標停在候選字之後")
        _ = Polling.wait(timeout: 3) {
            screen.savedNote != nil
        }
        XCTAssertEqual(screen.savedNote, "已付訂金小X", "Store 應保存欄位顯示的文字")
    }

    // spectra-scenario: shared-presentation-store / Composing Zhuyin text
    /// 驗證游標不在尾端時逐鍵組字並選字，文字插入在游標處，游標停在選定的字之後而不是跳到尾端
    ///
    /// - Throws: UI 操作失敗時丟出 UITestError.stopped，系統未提供注音按鍵時丟出 XCTSkip
    func testFocusNoteFromLeft_游標不在尾端時注音組字_插入在游標處() throws {
        // Given
        let app = try launch(LaunchOptions(shouldShowSyntheticOrderList: true))
        let screen = SyntheticOrderListScreen(app: app)
        try screen.requireReady()
        try screen.focusNoteFromLeft()
        // 取得焦點時游標在尾端，再點一次才移到左側
        try screen.focusNoteFromLeft(dx: 0.01)
        try requireZhuyinKeys(in: app)

        // When
        try composeCandidate(in: app)
        screen.noteField.typeText("X")

        // Then
        _ = Polling.wait(timeout: 3) {
            screen.noteValue?.contains("小X") == true
        }
        let note = screen.noteValue ?? ""
        XCTAssertTrue(note.contains("小X"), "游標應停在候選字之後，實際值：\(note)")
        XCTAssertFalse(note.hasSuffix("小X"), "候選字應插入在游標處而不是尾端，實際值：\(note)")
        XCTAssertEqual(
            note.replacingOccurrences(of: "小X", with: ""),
            "已付訂金",
            "原有文字應完整保留"
        )
    }

    // spectra-scenario: shared-presentation-store / Composing Zhuyin text
    /// 驗證在搜尋欄逐鍵組字並選字後，欄位是選定的字，游標停在它之後
    ///
    /// - Throws: UI 操作失敗時丟出 UITestError.stopped，系統未提供注音按鍵時丟出 XCTSkip
    func testFocusSearchFromLeft_逐鍵注音組字_顯示候選字並接續輸入() throws {
        // Given
        let app = try launch(LaunchOptions(shouldShowSyntheticOrderList: true))
        let screen = SyntheticOrderListScreen(app: app)
        try screen.requireReady()
        let field = try screen.focusSearchFromLeft()
        try requireZhuyinKeys(in: app)

        // When
        try composeCandidate(in: app)
        field.typeText("X")

        // Then
        _ = Polling.wait(timeout: 3) {
            field.value as? String == "小X"
        }
        XCTAssertEqual(field.value as? String, "小X", "組字不應中斷，游標應停在候選字之後")
    }

    // spectra-scenario: shared-presentation-store / Typing a decimal separator
    /// 驗證金額欄輸入「12.」時小數點不消失，接著輸入「5」是「12.5」，收鍵盤後仍是 12.5
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusAmountFromLeft_輸入小數點再輸入數字_依序顯示輸入的內容() throws {
        // Given
        let app = try launch(LaunchOptions(shouldShowSyntheticOrderList: true))
        let screen = SyntheticOrderListScreen(app: app)
        try screen.requireReady()
        try screen.focusAmountFromLeft()

        // When
        screen.amountField.typeText("12.")
        _ = Polling.wait(timeout: 3) {
            screen.amountValue == "12."
        }
        let separatorValue = screen.amountValue
        screen.amountField.typeText("5")
        _ = Polling.wait(timeout: 3) {
            screen.amountValue == "12.5"
        }
        let typedValue = screen.amountValue
        try screen.dismissAmountKeyboard()
        _ = Polling.wait(timeout: 3) {
            screen.amountValue == "12.5"
        }
        let finalValue = screen.amountValue

        // Then
        XCTAssertEqual(separatorValue, "12.", "Store 收到 12 時不應改寫輸入中的小數點")
        XCTAssertEqual(typedValue, "12.5", "小數點後應能接著輸入")
        XCTAssertEqual(finalValue, "12.5", "收鍵盤後應顯示 Store 保存的金額")
    }

    // spectra-scenario: shared-presentation-store / Leaving a focused amount without typing
    /// 驗證金額欄取得焦點後草稿為空，沒有輸入就離開時顯示原本的 300，不變成 0
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusAmountFromLeft_未輸入即離開_還原原本的金額() throws {
        // Given
        let app = try launch(LaunchOptions(shouldShowSyntheticOrderList: true))
        let screen = SyntheticOrderListScreen(app: app)
        try screen.requireReady()
        try requireCondition(screen.amountValue == "300", in: app, "聚焦前金額應是 300")

        // When
        try screen.focusAmountFromLeft()
        let focusedValue = screen.amountValue
        try screen.dismissAmountKeyboard()
        _ = Polling.wait(timeout: 3) {
            screen.amountValue == "300"
        }
        let finalValue = screen.amountValue

        // Then
        XCTAssertEqual(focusedValue, "", "取得焦點時應顯示空草稿")
        XCTAssertEqual(finalValue, "300", "沒有輸入就離開時應還原原本的金額")
    }

    /// 驗證金額欄輸入「12.5」再全部刪除後離開，還原取得焦點當下的 300
    ///
    /// - Throws: 必要的 UI 操作或前置條件失敗時丟出 UITestError.stopped
    func testFocusAmountFromLeft_輸入後全部刪除_還原原本的金額() throws {
        // Given
        let app = try launch(LaunchOptions(shouldShowSyntheticOrderList: true))
        let screen = SyntheticOrderListScreen(app: app)
        try screen.requireReady()
        try screen.focusAmountFromLeft()
        screen.amountField.typeText("12.5")
        let hasTypedAmount = Polling.wait(timeout: 3) {
            screen.amountValue == "12.5"
        }
        try requireCondition(hasTypedAmount, in: app, "刪除前金額欄應是 12.5")

        // When
        screen.amountField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4))
        _ = Polling.wait(timeout: 3) {
            screen.amountValue == ""
        }
        let emptiedValue = screen.amountValue
        try screen.dismissAmountKeyboard()
        _ = Polling.wait(timeout: 3) {
            screen.amountValue == "300"
        }
        let finalValue = screen.amountValue

        // Then
        XCTAssertEqual(emptiedValue, "", "全部刪除後草稿應為空")
        XCTAssertEqual(finalValue, "300", "清空後離開應還原取得焦點當下的金額")
    }
}

// MARK: - Computed Properties

private extension SyntheticOrderListUITests {

    /// 以注音組成候選字「小」需要的軟體鍵盤按鍵
    var zhuyinKeys: [String] {
        ["ㄒ", "ㄧ", "ㄠ", "三聲、"]
    }
}

// MARK: - Private Method

private extension SyntheticOrderListUITests {

    /// 確認系統鍵盤有組字需要的注音按鍵，沒有時略過測試
    ///
    /// - Parameter app: 受測 App
    /// - Throws: 缺少按鍵時丟出 XCTSkip
    func requireZhuyinKeys(in app: XCUIApplication) throws {
        for symbol in zhuyinKeys {
            guard app.waitForKeyboardKey(symbol, timeout: 2) else {
                throw XCTSkip("系統鍵盤未提供注音按鍵「\(symbol)」，無法驗證逐鍵組字的外部環境差異")
            }
        }
    }

    /// 逐鍵輸入注音並點選候選字「小」
    ///
    /// - Parameter app: 受測 App
    /// - Throws: 按鍵或候選字不可點時丟出測試錯誤
    func composeCandidate(in app: XCUIApplication) throws(UITestError) {
        for symbol in zhuyinKeys {
            try app.tapKeyboardKey(symbol)
        }
        try app.tapKeyboardCandidate("小")
    }
}
