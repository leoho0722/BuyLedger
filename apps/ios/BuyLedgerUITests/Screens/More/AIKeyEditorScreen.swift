//
//  AIKeyEditorScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

import XCTest

/// 自填 AI 摘要金鑰 sheet 的 Page Object
@MainActor
struct AIKeyEditorScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension AIKeyEditorScreen {

    /// 儲存鍵目前能不能點
    var isSaveEnabled: Bool {
        app.buttons[BLAccessibilityID.Settings.aiKeySaveButton].isEnabled
    }

    /// 是否顯示清除鍵，只有存過自己的金鑰時才有
    var canClear: Bool {
        clearButton.exists
    }
}

// MARK: - Internal Method

extension AIKeyEditorScreen {

    /// 讀取輸入欄目前的值，內容以圓點遮蔽
    ///
    /// - Returns: 輸入欄的值；沒有輸入時是提示文字
    func fieldValue() -> String? {
        keyField.value as? String
    }

    /// 在輸入欄接著輸入文字
    ///
    /// - Parameters:
    ///   - text: 要輸入的文字
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func appendText(
        _ text: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try keyField.appendText(text, in: app, file: file, line: line)
    }

    /// 點儲存鍵並等待 sheet 關閉
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 儲存鍵無法點擊或 sheet 沒有關閉時丟出測試錯誤
    func save(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        try app.buttons[BLAccessibilityID.Settings.aiKeySaveButton]
            .tapAfterWaiting(in: app, file: file, line: line)
        try requireClosed(file: file, line: line)
    }

    /// 點清除鍵，確認對話框說明金鑰會從哪些裝置移除、之後改用誰的服務，再選擇取消
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 確認對話框沒有出現、訊息不符或沒有關閉時丟出測試錯誤
    func cancelClear(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        try clearButton.tapAfterWaiting(in: app, file: file, line: line)
        try app.assertAlertMessage(
            contains: "金鑰會從這台裝置和所有同步 iCloud 鑰匙圈的裝置移除，之後改用 BuyLedger 提供的服務",
            file: file,
            line: line
        )
        try app.tapAlertButton(label: "取消", file: file, line: line)
        guard app.waitForAlertDismissal(timeout: 5) else {
            try app.stopWithDiagnostics("取消後清除的確認仍在畫面上", file: file, line: line)
        }
    }

    /// 點清除鍵並確認，等待 sheet 關閉
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 確認對話框沒有出現或 sheet 沒有關閉時丟出測試錯誤
    func confirmClear(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        try clearButton.tapAfterWaiting(in: app, file: file, line: line)
        try app.tapAlertButton(
            BLAccessibilityID.Settings.aiKeyClearConfirmButton,
            file: file,
            line: line
        )
        try requireClosed(file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension AIKeyEditorScreen: ScreenProtocol {

    /// sheet 表單的 identifier
    var rootIdentifier: String {
        BLAccessibilityID.Settings.aiKeyEditorRoot
    }
}

// MARK: - Private Method

private extension AIKeyEditorScreen {

    /// 金鑰的輸入欄
    var keyField: XCUIElement {
        app.secureTextFields[BLAccessibilityID.Settings.aiKeyField]
    }

    /// 清除鍵
    var clearButton: XCUIElement {
        app.buttons[BLAccessibilityID.Settings.aiKeyClearButton]
    }

    /// 等待 sheet 離開畫面
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: sheet 沒有關閉時丟出測試錯誤
    func requireClosed(file: StaticString, line: UInt) throws(UITestError) {
        guard rootElement.waitForNonExistence(timeout: 10) else {
            try app.stopWithDiagnostics("自填金鑰的 sheet 沒有關閉", file: file, line: line)
        }
    }
}
