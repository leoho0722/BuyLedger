//
//  SystemPromptVerifier.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/30.
//

import XCTest

/// 檢查 UI 測試期間有沒有出現系統層級彈窗
@MainActor
struct SystemPromptVerifier {

    // MARK: - Properties

    /// 受測 App，用於附上失敗診斷
    private let app: XCUIApplication

    /// 系統彈窗所在的 SpringBoard bundle identifier
    private let springboardBundleIdentifier = "com.apple.springboard"

    // MARK: - Init

    /// 指定受測的畫面
    ///
    /// - Parameter app: 受測 App，用於附上失敗診斷
    init(app: XCUIApplication) {
        self.app = app
    }
}

// MARK: - Internal Method

extension SystemPromptVerifier {

    /// 確認 SpringBoard 沒有系統層級彈窗，有則附診斷失敗
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 出現系統層級彈窗時丟出測試錯誤
    func assertNoSystemPrompt(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let springboard = XCUIApplication(bundleIdentifier: springboardBundleIdentifier)
        guard springboard.alerts.count == 0 else {
            try app.stopWithDiagnostics(
                "出現系統層級彈窗，UI 測試替身未接管授權",
                file: file,
                line: line
            )
        }
    }
}
