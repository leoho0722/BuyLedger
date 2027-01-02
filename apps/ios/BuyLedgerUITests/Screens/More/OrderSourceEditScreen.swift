//
//  OrderSourceEditScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/11/18.
//

import XCTest

/// 訂單來源編輯表單 (`OrderSourceEditFormSheet`) 的 Page Object
///
/// - Note: 自身費用列與接受付款方式區段依畫面順序定位，序位從 0 起算；付款方式費用列則跨區段攤平。
///   新增一列時選到哪個項目由主檔排序決定，測試不依賴它，要的項目由選單明確選取
@MainActor
struct OrderSourceEditScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension OrderSourceEditScreen {

    /// 名稱欄目前的文字；欄位不存在或值不是字串時為 `nil`
    var nameText: String? {
        let nameField = app.textFields[BLAccessibilityID.OrderSourceEdit.nameField]
        return nameField.exists ? nameField.value as? String : nil
    }

    /// 送出被擋下的原因文字；沒有顯示原因時為 `nil`
    var rejectionMessageText: String? {
        let identifier = BLAccessibilityID.OrderSourceEdit.rejectionMessage
        let message = app.descendants(matching: .any)[identifier].firstMatch
        return message.exists ? message.label : nil
    }

    /// 目前呈現中的訂單來源表單數量，用來確認表單沒有疊出第二層
    ///
    /// - Note: `app.sheets` 不含 SwiftUI sheet，故以表單根識別碼計數
    var presentedRootCount: Int {
        app.descendants(matching: .any)
            .matching(identifier: BLAccessibilityID.OrderSourceEdit.root)
            .count
    }
}

// MARK: - Internal Method

extension OrderSourceEditScreen {

    /// 清空名稱欄後輸入新名稱
    ///
    /// - Parameters:
    ///   - name: 要輸入的訂單來源名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typeName(
        _ name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try app.textFields[BLAccessibilityID.OrderSourceEdit.nameField].clearAndType(
            name,
            in: app,
            file: file,
            line: line
        )
    }

    /// 點「新增費用」，在訂單來源自身的費用清單末端加一列
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapAddFee(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.OrderSourceEdit.addFeeButton]
        try button.tapAfterWaiting(
            in: app,
            elementName: "訂單來源表單新增費用按鈕",
            file: file,
            line: line
        )
    }

    /// 點「新增接受的付款方式」，在接受清單末端加一個付款方式區段
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapAddAcceptedPaymentMethod(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.OrderSourceEdit.addAcceptedPaymentMethodButton]
        try button.tapAfterWaiting(
            in: app,
            elementName: "訂單來源表單新增接受付款方式按鈕",
            file: file,
            line: line
        )
    }

    /// 在自身費用指定序位那一列的費用項目選單選取費用項目
    ///
    /// - Parameters:
    ///   - name: 要選取的費用項目名稱
    ///   - index: 自身費用列的序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 選單無法展開或選項未出現時丟出測試錯誤
    func selectFeeItem(
        _ name: String,
        at index: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try app.selectPickerOption(
            of: feeItemPicker(at: index),
            label: name,
            file: file,
            line: line
        )
    }

    /// 清空自身費用指定序位那一列的數值欄後輸入新數值並收起數字鍵盤，比例以百分比輸入
    ///
    /// - Parameters:
    ///   - text: 要輸入的數值文字
    ///   - index: 自身費用列的序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typeFeeValue(
        _ text: String,
        at index: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = feeValueField(at: index)
        try field.clearAndType(
            text,
            in: app,
            file: file,
            line: line
        )
        try field.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 在指定序位的接受付款方式區段選取付款方式
    ///
    /// - Parameters:
    ///   - name: 要選取的付款方式名稱
    ///   - index: 接受付款方式區段的序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 選單無法展開或選項未出現時丟出測試錯誤
    func selectPaymentMethod(
        _ name: String,
        at index: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try app.selectPickerOption(
            of: paymentMethodPicker(at: index),
            label: name,
            file: file,
            line: line
        )
    }

    /// 點指定接受的付款方式底下的「新增費用」按鈕
    ///
    /// - Parameters:
    ///   - methodIndex: 接受付款方式區段的序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 按鈕無法操作時丟出測試錯誤
    func tapAddPaymentFee(
        inAcceptedPaymentMethodAt methodIndex: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let button = app.buttons[
            BLAccessibilityID.OrderSourceEdit.addPaymentFeeButton(index: methodIndex)
        ]
        try button.tapAfterWaiting(
            in: app,
            elementName: "接受付款方式新增費用按鈕",
            file: file,
            line: line
        )
    }

    /// 在指定接受的付款方式費用列選取費用項目
    ///
    /// - Parameters:
    ///   - name: 要選取的費用項目名稱
    ///   - paymentFeeIndex: 跨所有接受付款方式區段攤平後的費用列序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 選單無法展開或選項未出現時丟出測試錯誤
    func selectPaymentFeeItem(
        _ name: String,
        atPaymentFeeIndex paymentFeeIndex: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try app.selectPickerOption(
            of: paymentFeePicker(at: paymentFeeIndex),
            label: name,
            file: file,
            line: line
        )
    }

    /// 清空指定接受的付款方式費用列後輸入數值並收起數字鍵盤，比例以百分比輸入
    ///
    /// - Parameters:
    ///   - text: 要輸入的數值文字
    ///   - paymentFeeIndex: 跨所有接受付款方式區段攤平後的費用列序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typePaymentFeeValue(
        _ text: String,
        atPaymentFeeIndex paymentFeeIndex: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = paymentFeeValueField(at: paymentFeeIndex)
        try field.clearAndType(
            text,
            in: app,
            file: file,
            line: line
        )
        try field.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 讀取自身費用指定序位那一列目前選取的費用項目名稱
    ///
    /// - Parameter index: 自身費用列的序位
    /// - Returns: 選取的名稱；那一列不存在時為 `nil`
    func feeItemSelection(at index: Int) -> String? {
        selectedText(of: feeItemPicker(at: index))
    }

    /// 讀取自身費用指定序位那一列的數值欄文字
    ///
    /// - Parameter index: 自身費用列的序位
    /// - Returns: 數值欄的文字；那一列不存在或值不是字串時為 `nil`
    func feeValueText(at index: Int) -> String? {
        let field = feeValueField(at: index)
        return field.exists ? field.value as? String : nil
    }

    /// 讀取指定序位的接受付款方式區段目前選取的付款方式名稱
    ///
    /// - Parameter index: 接受付款方式區段的序位
    /// - Returns: 選取的名稱；那一個區段不存在時為 `nil`
    func paymentMethodSelection(at index: Int) -> String? {
        selectedText(of: paymentMethodPicker(at: index))
    }

    /// 讀取指定接受的付款方式費用列目前選取的費用項目名稱
    ///
    /// - Parameter paymentFeeIndex: 跨所有接受付款方式區段攤平後的費用列序位
    /// - Returns: 選取的名稱；那一列不存在時為 `nil`
    func paymentFeeItemSelection(atPaymentFeeIndex paymentFeeIndex: Int) -> String? {
        selectedText(of: paymentFeePicker(at: paymentFeeIndex))
    }

    /// 讀取指定接受的付款方式費用列的數值欄文字
    ///
    /// - Parameter paymentFeeIndex: 跨所有接受付款方式區段攤平後的費用列序位
    /// - Returns: 數值欄的文字；那一列不存在或值不是字串時為 `nil`
    func paymentFeeValueText(atPaymentFeeIndex paymentFeeIndex: Int) -> String? {
        let field = paymentFeeValueField(at: paymentFeeIndex)
        return field.exists ? field.value as? String : nil
    }

    /// 點工具列的儲存按鈕
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapSave(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.OrderSourceEdit.saveButton]
        try button.tapAfterWaiting(
            in: app,
            elementName: "訂單來源表單儲存按鈕",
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
        let button = app.buttons[BLAccessibilityID.OrderSourceEdit.cancelButton]
        try button.tapAfterWaiting(
            in: app,
            elementName: "訂單來源表單取消按鈕",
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

extension OrderSourceEditScreen: ScreenProtocol {

    /// 訂單來源表單根元素的識別碼，取自 `BLAccessibilityID.OrderSourceEdit.root`
    var rootIdentifier: String {
        BLAccessibilityID.OrderSourceEdit.root
    }
}

// MARK: - Private Method

private extension OrderSourceEditScreen {

    /// 取得自身費用指定序位那一列的費用項目選單
    ///
    /// - Parameter index: 自身費用列的序位
    /// - Returns: 對應的選單元素
    func feeItemPicker(at index: Int) -> XCUIElement {
        let identifier = BLAccessibilityID.OrderSourceEdit.feeItemPicker(index: index)
        return app.descendants(matching: .any)[identifier].firstMatch
    }

    /// 取得自身費用指定序位那一列的數值欄
    ///
    /// - Parameter index: 自身費用列的序位
    /// - Returns: 對應的數值欄元素
    func feeValueField(at index: Int) -> XCUIElement {
        app.textFields[BLAccessibilityID.OrderSourceEdit.feeValueField(index: index)]
    }

    /// 取得指定序位的接受付款方式區段的付款方式選單
    ///
    /// - Parameter index: 接受付款方式區段的序位
    /// - Returns: 對應的選單元素
    func paymentMethodPicker(at index: Int) -> XCUIElement {
        let identifier = BLAccessibilityID.OrderSourceEdit.paymentMethodPicker(index: index)
        return app.descendants(matching: .any)[identifier].firstMatch
    }

    /// 依跨接受付款方式區段攤平後的序位取得付款方式費用項目選單
    ///
    /// - Parameter paymentFeeIndex: 跨所有接受付款方式區段攤平後的費用列序位
    /// - Returns: 對應的選單元素
    func paymentFeePicker(at paymentFeeIndex: Int) -> XCUIElement {
        let identifier = BLAccessibilityID.OrderSourceEdit.paymentFeeItemPicker(
            index: paymentFeeIndex
        )
        return app.descendants(matching: .any)[identifier].firstMatch
    }

    /// 依跨接受付款方式區段攤平後的序位取得付款方式費用數值欄
    ///
    /// - Parameter paymentFeeIndex: 跨所有接受付款方式區段攤平後的費用列序位
    /// - Returns: 對應的數值欄元素
    func paymentFeeValueField(at paymentFeeIndex: Int) -> XCUIElement {
        let identifier = BLAccessibilityID.OrderSourceEdit.paymentFeeValueField(
            index: paymentFeeIndex
        )
        return app.textFields[identifier]
    }

    /// 讀選單目前選取的文字
    ///
    /// - Parameter picker: 選單元素
    /// - Returns: 選取的文字；元素不存在時為 `nil`
    /// - Note: 選單式 Picker 的 `value` 是空的，選取值併在 `label`，格式為「選單標題、選取值」
    func selectedText(of picker: XCUIElement) -> String? {
        guard picker.exists else {
            return nil
        }
        if let value = picker.value as? String, !value.isEmpty {
            return value
        }
        return picker.label.components(separatedBy: "、").last
    }
}
