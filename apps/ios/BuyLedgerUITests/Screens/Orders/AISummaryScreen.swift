//
//  AISummaryScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// AI 商品明細總結 sheet 的 Page Object
@MainActor
struct AISummaryScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Internal Method

extension AISummaryScreen {

    /// 摘要內容中的一段文字
    ///
    /// - Parameter text: 整段文字，和畫面上的一段相同
    /// - Returns: 對應的文字元素；取得憑證或產生摘要失敗時不存在
    func summaryText(_ text: String) -> XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.AISummary.summary]
            .staticTexts[text]
    }

    /// 點導覽列的關閉按鈕，收起 sheet
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapClose(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.AISummary.closeButton]
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension AISummaryScreen: ScreenProtocol {

    /// 總結 sheet 內容容器的識別碼，取自 `BLAccessibilityID.AISummary.root`
    var rootIdentifier: String {
        BLAccessibilityID.AISummary.root
    }
}
