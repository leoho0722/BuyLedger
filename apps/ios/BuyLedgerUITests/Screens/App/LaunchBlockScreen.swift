//
//  LaunchBlockScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 不能顯示主內容時，阻擋畫面的 Page Object；選擇怎麼開始的復原畫面也是同一個畫面
@MainActor
struct LaunchBlockScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Nested Types

extension LaunchBlockScreen {

    /// 要先確認才會執行的動作
    enum Action {

        /// 移開共用資料庫
        case moveAside

        /// 以空白帳本開始
        case startEmpty

        /// 從舊資料重新匯入
        case importRetired

        /// 按鈕的 identifier
        var identifier: String {
            switch self {
            case .moveAside:
                return BLAccessibilityID.LaunchBlock.moveAsideButton

            case .startEmpty:
                return BLAccessibilityID.LaunchBlock.startEmptyButton

            case .importRetired:
                return BLAccessibilityID.LaunchBlock.importRetiredButton
            }
        }

        /// 確認視窗的標題
        var confirmationTitle: String {
            switch self {
            case .moveAside:
                return "要改用新的帳本嗎？"

            case .startEmpty:
                return "以空白帳本開始"

            case .importRetired:
                return "從舊資料重新匯入"
            }
        }

        /// 確認視窗的執行鍵
        var confirmationLabel: String {
            switch self {
            case .moveAside:
                return "改用新的帳本"

            case .startEmpty, .importRetired:
                return "繼續"
            }
        }
    }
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

    /// 按下一個動作，確認視窗的標題與說明符合預期後按執行鍵
    ///
    /// - Parameters:
    ///   - action: 要執行的動作
    ///   - message: 確認視窗的說明要包含的文字
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func confirm(
        _ action: Action,
        message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try app.buttons[action.identifier].tapAfterWaiting(in: app, file: file, line: line)
        try app.assertAlertMessage(contains: action.confirmationTitle, file: file, line: line)
        try app.assertAlertMessage(contains: message, file: file, line: line)
        try app.tapAlertButton(label: action.confirmationLabel, file: file, line: line)
    }

    /// 等一個動作的按鈕出現，取得按鈕上的文字
    ///
    /// - Parameter action: 要讀取的動作
    /// - Returns: 按鈕的文字，逾時仍沒有出現時為 `nil`
    func waitForTitle(of action: Action) -> String? {
        let button = app.buttons[action.identifier]
        guard button.waitForExistence(timeout: 10) else {
            return nil
        }
        return button.label
    }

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
