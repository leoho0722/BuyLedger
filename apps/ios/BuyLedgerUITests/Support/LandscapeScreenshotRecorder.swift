//
//  LandscapeScreenshotRecorder.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/30.
//

import XCTest

/// 為裝置轉向的 UI 測試附上橫向截圖
@MainActor
struct LandscapeScreenshotRecorder {

    // MARK: - Properties

    /// 受測 App
    private let app: XCUIApplication

    /// 接收附件的測試
    private let testCase: XCTestCase

    // MARK: - Init

    /// 指定受測的畫面
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - testCase: 接收附件的測試
    init(app: XCUIApplication, testCase: XCTestCase) {
        self.app = app
        self.testCase = testCase
    }
}

// MARK: - Internal Method

extension LandscapeScreenshotRecorder {

    /// 確認視窗仍是橫向後附上 App 的截圖 (橫向時只擷取到部分畫面)，附件保留在 result bundle
    ///
    /// - Parameters:
    ///   - name: 附件名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 視窗已不是橫向時丟出測試錯誤
    func attachScreenshot(
        named name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let isLandscape = testCase.waitForLandscapeWindow(of: app, timeout: 5)
        try testCase.requireCondition(
            isLandscape,
            in: app,
            "截圖「\(name)」前視窗不是橫向",
            file: file,
            line: line
        )

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        testCase.add(attachment)
    }
}
