//
//  LaunchBlockScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 不能顯示主內容時，阻擋畫面的 Page Object
@MainActor
struct LaunchBlockScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Internal Method

extension LaunchBlockScreen {

    /// 按下改用新帳本的按鈕，確認視窗的標題與說明符合預期後按執行鍵
    ///
    /// - Parameters:
    ///   - message: 確認視窗的說明要包含的文字
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func confirmMoveAside(
        message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try app.buttons[BLAccessibilityID.LaunchBlock.moveAsideButton]
            .tapAfterWaiting(in: app, file: file, line: line)
        try app.assertAlertMessage(contains: "要改用新的帳本嗎？", file: file, line: line)
        try app.assertAlertMessage(contains: message, file: file, line: line)
        try app.tapAlertButton(label: "改用新的帳本", file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension LaunchBlockScreen: ScreenProtocol {

    /// 阻擋畫面的根 identifier
    var rootIdentifier: String {
        BLAccessibilityID.LaunchBlock.root
    }
}
