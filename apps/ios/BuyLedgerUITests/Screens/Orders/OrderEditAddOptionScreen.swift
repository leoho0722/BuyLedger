//
//  OrderEditAddOptionScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/27.
//

import XCTest

/// 訂單表單推入的新增選項頁 (訂單來源、類別與對帳狀態) 的 Page Object
///
/// - Note: 付款方式的新增頁和付款方式編輯器是同一個元件，使用 `PaymentMethodEditorScreen`
@MainActor
struct OrderEditAddOptionScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension OrderEditAddOptionScreen {

    /// 名稱欄是否存在而且沒有輸入文字，空欄位的值是空字串或提示文字
    var isNameEmpty: Bool {
        guard nameField.exists else {
            return false
        }
        let value = nameField.value as? String ?? ""
        return value.isEmpty || value == nameField.placeholderValue
    }
}

// MARK: - Internal Method

extension OrderEditAddOptionScreen {

    /// 清空並填入選項名稱
    ///
    /// - Parameters:
    ///   - name: 要新增的選項名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typeName(
        _ name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try nameField.clearAndType(
            name,
            in: app,
            file: file,
            line: line
        )
    }

    /// 點工具列的新增鈕送出名稱
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapConfirm(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.OrderEdit.addOptionConfirmButton]
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 點 Back 鍵放棄這次新增，回到推入它的選擇器
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 找不到可互動的返回鍵時丟出測試錯誤
    func tapBack(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        try app.tapUniqueNativeBackButton(file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension OrderEditAddOptionScreen: ScreenProtocol {

    /// 新增選項頁表單容器的識別碼，取自 `BLAccessibilityID.OrderEdit.addOptionRoot`
    var rootIdentifier: String {
        BLAccessibilityID.OrderEdit.addOptionRoot
    }
}

// MARK: - Private Method

private extension OrderEditAddOptionScreen {

    /// 選項名稱的輸入欄
    var nameField: XCUIElement {
        app.textFields[BLAccessibilityID.OrderEdit.addOptionNameField]
    }
}
