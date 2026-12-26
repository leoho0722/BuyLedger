//
//  FeeItemEditScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/11/18.
//

import XCTest

/// 費用項目編輯表單 (`FeeItemEditFormSheet`) 的 Page Object，新增與編輯共用
@MainActor
struct FeeItemEditScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Nested Types

extension FeeItemEditScreen {

    /// 表單上可選的算法
    enum Calculation {

        /// 比例
        case rate

        /// 固定金額
        case fixedAmount
    }
}

// MARK: - Computed Properties

extension FeeItemEditScreen {

    /// 名稱欄目前的文字；欄位不存在或值不是字串時為 `nil`
    var nameText: String? {
        nameField.exists ? nameField.value as? String : nil
    }

    /// 名稱欄上緣在畫面上的位置；捲出畫面而不存在時為負無限大
    var nameFieldTop: CGFloat {
        nameField.exists ? nameField.frame.minY : -.infinity
    }

    /// 預設值欄目前的文字；欄位不存在或值不是字串時為 `nil`
    var valueText: String? {
        valueField.exists ? valueField.value as? String : nil
    }

    /// 送出被擋下的原因文字；沒有顯示原因時為 `nil`
    var problemMessageText: String? {
        let message = app.descendants(matching: .any)[BLAccessibilityID.FeeItemEdit.problemMessage]
            .firstMatch
        return message.exists ? message.label : nil
    }

    /// 目前呈現中的費用項目表單數量，用來確認表單沒有疊出第二層
    ///
    /// - Note: `app.sheets` 不含 SwiftUI sheet，故以表單根識別碼計數
    var presentedRootCount: Int {
        app.descendants(matching: .any)
            .matching(identifier: BLAccessibilityID.FeeItemEdit.root)
            .count
    }

    /// 目前 alert 上所有按鈕的標籤，沒有 alert 時為空陣列
    var alertButtonLabels: [String] {
        let alert = app.alerts.firstMatch
        guard alert.exists else {
            return []
        }
        return alert.buttons.allElementsBoundByIndex.map(\.label)
    }
}

// MARK: - Internal Method

extension FeeItemEditScreen {

    /// 清空名稱欄後輸入新名稱
    ///
    /// - Parameters:
    ///   - name: 要輸入的費用項目名稱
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

    /// 在算法選單選取指定算法
    ///
    /// - Parameters:
    ///   - calculation: 要選取的算法
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 選單無法展開或選項未出現時丟出測試錯誤
    func selectCalculation(
        _ calculation: Calculation,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let identifier = BLAccessibilityID.FeeItemEdit.calculationPicker
        let picker = app.descendants(matching: .any)[identifier].firstMatch
        let label: String
        switch calculation {
        case .rate:
            label = "比例"

        case .fixedAmount:
            label = "固定金額"
        }
        try app.selectPickerOption(
            of: picker,
            label: label,
            file: file,
            line: line
        )
    }

    /// 清空預設值欄後輸入新數值並收起數字鍵盤，比例以百分比輸入
    ///
    /// - Parameters:
    ///   - text: 要輸入的數值文字
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typeDefaultValue(
        _ text: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try valueField.clearAndType(
            text,
            in: app,
            file: file,
            line: line
        )
        try valueField.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 讀取新訂單自動帶入開關目前是否開啟
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 開關目前是否開啟
    /// - Throws: 開關不存在或值無法讀取時丟出測試錯誤
    func isAppliesToNewOrdersOn(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> Bool {
        let toggle = appliesToNewOrdersToggle
        guard toggle.exists else {
            try app.stopWithDiagnostics("新訂單自動帶入開關不存在", file: file, line: line)
        }
        guard let value = toggle.value as? String else {
            try app.stopWithDiagnostics("新訂單自動帶入開關值無法讀取", file: file, line: line)
        }
        switch value {
        case "1":
            return true

        case "0":
            return false

        default:
            try app.stopWithDiagnostics("新訂單自動帶入開關值無效", file: file, line: line)
        }
    }

    /// 點新訂單自動帶入開關並等待值翻轉
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 開關值無法讀取、無法點擊或點擊後未翻轉時丟出測試錯誤
    func toggleAppliesToNewOrders(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let toggle = appliesToNewOrdersToggle
        if !toggle.waitUntilHittable() {
            try app.scrollToHittable(
                toggle,
                within: rootElement,
                file: file,
                line: line
            )
        }
        guard let previousValue = toggle.value as? String else {
            try app.stopWithDiagnostics("新訂單自動帶入開關目前沒有可讀取的值", file: file, line: line)
        }
        try toggle.switches.firstMatch.tapAfterWaiting(in: app, file: file, line: line)
        guard Polling.wait(timeout: 5, until: { (toggle.value as? String) != previousValue }) else {
            try app.stopWithDiagnostics("點擊後新訂單自動帶入開關值未翻轉", file: file, line: line)
        }
    }

    /// 點工具列的儲存按鈕
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapSave(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.FeeItemEdit.saveButton]
        try button.tapAfterWaiting(
            in: app,
            elementName: "費用項目表單儲存按鈕",
            file: file,
            line: line
        )
    }

    /// 點工具列的取消按鈕
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapCancel(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.FeeItemEdit.cancelButton]
        try button.tapAfterWaiting(
            in: app,
            elementName: "費用項目表單取消按鈕",
            file: file,
            line: line
        )
    }

    /// 等待表單關閉
    ///
    /// - Parameter timeout: 等待表單根消失的秒數
    /// - Returns: 表單是否在逾時前關閉
    func waitUntilClosed(timeout: TimeInterval = 10) -> Bool {
        rootElement.waitForNonExistence(timeout: timeout)
    }
}

// MARK: - ScreenProtocol

extension FeeItemEditScreen: ScreenProtocol {

    /// 費用項目表單根元素的識別碼，取自 `BLAccessibilityID.FeeItemEdit.root`
    var rootIdentifier: String {
        BLAccessibilityID.FeeItemEdit.root
    }
}

// MARK: - Private Method

private extension FeeItemEditScreen {

    /// 名稱輸入欄位
    var nameField: XCUIElement {
        app.textFields[BLAccessibilityID.FeeItemEdit.nameField]
    }

    /// 預設值輸入欄位
    var valueField: XCUIElement {
        app.textFields[BLAccessibilityID.FeeItemEdit.valueField]
    }

    /// 新訂單自動帶入開關
    var appliesToNewOrdersToggle: XCUIElement {
        app.switches[BLAccessibilityID.FeeItemEdit.appliesToNewOrdersToggle]
    }
}
