//
//  DataMigrationStatusScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/24.
//

import XCTest

/// 資料遷移狀態頁的 Page Object
@MainActor
struct DataMigrationStatusScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension DataMigrationStatusScreen {

    /// 目前模式的文字；列不存在或值不是字串時為 `nil`
    var modeText: String? {
        valueText(of: BLAccessibilityID.MigrationStatus.modeRow)
    }

    /// 完成時間的文字；列不存在或值不是字串時為 `nil`
    var completionTimeText: String? {
        valueText(of: BLAccessibilityID.MigrationStatus.completionTimeRow)
    }

    /// 使用中的資料庫的文字；列不存在或值不是字串時為 `nil`
    var primaryStoreText: String? {
        valueText(of: BLAccessibilityID.MigrationStatus.primaryStoreRow)
    }

    /// 改用共用資料庫的時間的文字；列不存在或值不是字串時為 `nil`
    var switchTimeText: String? {
        valueText(of: BLAccessibilityID.MigrationStatus.switchTimeRow)
    }

    /// 寫回原本資料庫的狀況的文字；列不存在或值不是字串時為 `nil`
    var writeBackText: String? {
        valueText(of: BLAccessibilityID.MigrationStatus.writeBackRow)
    }

    /// 能不能換回前一個版本的文字；列不存在或值不是字串時為 `nil`
    var rollbackText: String? {
        valueText(of: BLAccessibilityID.MigrationStatus.rollbackRow)
    }

    /// 每次儲存寫入另一個資料庫的次數的文字；列不存在或值不是字串時為 `nil`
    var writeCountText: String? {
        valueText(of: BLAccessibilityID.MigrationStatus.writeCountRow)
    }

    /// 需要處理的原因的文字；沒有需要處理的事時為 `nil`
    var attentionText: String? {
        let message = element(BLAccessibilityID.MigrationStatus.attentionMessage)
        return message.exists ? message.label : nil
    }

    /// 重新檢查按鈕是否出現
    var hasRecheckButton: Bool {
        app.buttons[BLAccessibilityID.MigrationStatus.recheckButton].exists
    }
}

// MARK: - Internal Method

extension DataMigrationStatusScreen {

    /// 讀取一種紀錄在兩個資料庫的筆數文字
    ///
    /// - Parameter entity: 紀錄種類的原始字串
    /// - Returns: 兩個筆數的文字；列不存在或值不是字串時為 `nil`
    func countText(of entity: String) -> String? {
        valueText(of: BLAccessibilityID.MigrationStatus.countRow(entity))
    }

    /// 捲動到一種紀錄的筆數列
    ///
    /// - Parameters:
    ///   - entity: 紀錄種類的原始字串
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func revealCount(
        of entity: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try reveal(BLAccessibilityID.MigrationStatus.countRow(entity), file: file, line: line)
    }

    /// 捲動到寫入次數列
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func revealWriteCount(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try reveal(BLAccessibilityID.MigrationStatus.writeCountRow, file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension DataMigrationStatusScreen: ScreenProtocol {

    /// 狀態頁的畫面根 identifier
    var rootIdentifier: String {
        BLAccessibilityID.MigrationStatus.root
    }
}

// MARK: - Private Method

private extension DataMigrationStatusScreen {

    /// 以 identifier 命中畫面上的元素 (不限型別)
    ///
    /// - Parameter identifier: 目標元素的 accessibility identifier
    /// - Returns: 命中的畫面元素
    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    /// 列不在畫面上時捲動到看得見的位置
    ///
    /// - Parameters:
    ///   - identifier: 列的 accessibility identifier
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func reveal(
        _ identifier: String,
        file: StaticString,
        line: UInt
    ) throws(UITestError) {
        let row = element(identifier)
        if !row.isHittableOnScreen {
            try app.scrollToHittable(row, within: rootElement, file: file, line: line)
        }
    }

    /// 讀取一列放在 `accessibilityValue` 的文字
    ///
    /// - Parameter identifier: 列的 accessibility identifier
    /// - Returns: 列的文字；列不存在或值不是字串時為 `nil`
    func valueText(of identifier: String) -> String? {
        let row = element(identifier)
        return row.exists ? row.value as? String : nil
    }
}
