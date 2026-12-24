//
//  SyntheticOrderListScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

/// 合成訂單清單的 Page Object，以啟動選項 `shouldShowSyntheticOrderList` 直接抵達
@MainActor
struct SyntheticOrderListScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension SyntheticOrderListScreen {

    /// 自由文字欄
    var noteField: XCUIElement {
        app.textFields[BLAccessibilityID.SyntheticOrderList.noteField].firstMatch
    }

    /// 自由文字欄目前的可及性值，尚未取得值時為缺值
    var noteValue: String? {
        noteField.value as? String
    }

    /// 金額欄
    var amountField: XCUIElement {
        app.textFields[BLAccessibilityID.SyntheticOrderList.amountField].firstMatch
    }

    /// 金額欄目前的可及性值，尚未取得值時為缺值
    var amountValue: String? {
        amountField.value as? String
    }

    /// 最近一次儲存的自由文字，還沒有儲存時為缺值
    var savedNote: String? {
        let text = app.staticTexts[BLAccessibilityID.SyntheticOrderList.savedNote].firstMatch
        return text.exists ? text.label : nil
    }
}

// MARK: - Internal Method

extension SyntheticOrderListScreen {

    /// 點自由文字欄左側取得焦點，等鍵盤就位；欄位已取得焦點時移動游標
    ///
    /// - Parameters:
    ///   - dx: 欄位內點擊位置的水平比例
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func focusNoteFromLeft(
        dx: CGFloat = 0.04,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try noteField.tapLeftToFocus(in: app, dx: dx, file: file, line: line)
    }

    /// 點搜尋欄左側取得焦點，等鍵盤就位
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 取得焦點的搜尋欄
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func focusSearchFromLeft(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> XCUIElement {
        let field = try app.hittableSearchField(file: file, line: line)
        // 左緣是放大鏡，點在它右邊的文字區
        try field.tapLeftToFocus(in: app, dx: 0.12, file: file, line: line)
        return field
    }

    /// 點金額欄左側取得焦點，等鍵盤就位
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func focusAmountFromLeft(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try amountField.tapLeftToFocus(in: app, file: file, line: line)
    }

    /// 收起金額欄的數字鍵盤並解除焦點
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func dismissAmountKeyboard(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try amountField.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 點擊儲存
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapSave(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        try app.buttons[BLAccessibilityID.SyntheticOrderList.saveButton].firstMatch
            .tapAfterWaiting(in: app, file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension SyntheticOrderListScreen: ScreenProtocol {

    /// 判定合成訂單清單就緒時使用的根元素識別碼
    var rootIdentifier: String { BLAccessibilityID.SyntheticOrderList.root }
}
