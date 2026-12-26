//
//  LaunchBlockScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 資料遷移沒有完成而不能顯示主內容時，阻擋畫面的 Page Object
@MainActor
struct LaunchBlockScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension LaunchBlockScreen {

    /// 阻擋畫面顯示的每一段文字
    var texts: [String] {
        rootElement.staticTexts.allElementsBoundByIndex.map(\.label)
    }

    /// 重試按鈕是否出現
    var hasRetryButton: Bool {
        app.buttons[BLAccessibilityID.LaunchBlock.retryButton].exists
    }
}

// MARK: - Internal Method

extension LaunchBlockScreen {

    /// 打開資料遷移狀態頁並等待它就緒
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的資料遷移狀態頁
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func openMigrationStatus(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> DataMigrationStatusScreen {
        try app.buttons[BLAccessibilityID.LaunchBlock.migrationStatusButton]
            .tapAfterWaiting(in: app, file: file, line: line)
        let status = DataMigrationStatusScreen(app: app)
        try status.requireReady(file: file, line: line)
        return status
    }
}

// MARK: - ScreenProtocol

extension LaunchBlockScreen: ScreenProtocol {

    /// 阻擋畫面的根 identifier
    var rootIdentifier: String {
        BLAccessibilityID.LaunchBlock.root
    }
}
