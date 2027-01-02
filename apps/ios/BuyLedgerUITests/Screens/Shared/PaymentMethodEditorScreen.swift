//
//  PaymentMethodEditorScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/10/17.
//

import XCTest

/// 付款方式編輯器 (`PaymentMethodEditorSheet`) 的 Page Object
@MainActor
struct PaymentMethodEditorScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension PaymentMethodEditorScreen {

    /// 無卡旗標開關目前是否為開啟狀態；開關不存在時為 `false`
    var isCardlessOn: Bool {
        let toggle = cardlessToggle
        return toggle.exists && (toggle.value as? String) == "1"
    }
}

// MARK: - Internal Method

extension PaymentMethodEditorScreen {

    /// 等待編輯器的導覽列出現系統返回鍵
    ///
    /// - Parameter timeout: 等待返回鍵出現的秒數
    /// - Returns: 含儲存按鈕的導覽列是否有系統返回鍵；編輯器是推入的畫面時才有
    func waitForSystemBackButton(timeout: TimeInterval = 10) -> Bool {
        app.navigationBars
            .containing(
                .any,
                identifier: BLAccessibilityID.LookupManagement.paymentMethodSaveButton
            )
            .buttons[SystemAccessibilityID.backButton]
            .waitForExistence(timeout: timeout)
    }

    /// 清空並填入付款方式名稱
    ///
    /// - Parameters:
    ///   - name: 要填入的付款方式名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typeName(
        _ name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.LookupManagement.paymentMethodNameField]
        try field.clearAndType(
            name,
            in: app,
            file: file,
            line: line
        )
    }

    /// 點付款方式表單內的無卡旗標開關並等待值翻轉
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 開關值無法讀取、無法點擊或點擊後未翻轉時丟出測試錯誤
    func toggleCardless(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        try toggle(
            cardlessToggle,
            label: "無卡",
            file: file,
            line: line
        )
    }

    /// 將無卡旗標開關捲入可點範圍
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 開關無法捲入可點範圍時丟出測試錯誤
    func revealCardlessToggle(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try reveal(cardlessToggle, file: file, line: line)
    }

    /// 點付款方式表單內的銀行匯款旗標開關並等待值翻轉
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 開關值無法讀取、無法點擊或點擊後未翻轉時丟出測試錯誤
    func toggleBankTransfer(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try toggle(
            bankTransferToggle,
            label: "銀行匯款",
            file: file,
            line: line
        )
    }

    /// 點工具列的儲存按鈕
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapSave(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.LookupManagement.paymentMethodSaveButton]
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension PaymentMethodEditorScreen: ScreenProtocol {

    /// 付款方式編輯器表單容器的識別碼，取自 `BLAccessibilityID.LookupManagement.paymentMethodEditorRoot`
    var rootIdentifier: String {
        BLAccessibilityID.LookupManagement.paymentMethodEditorRoot
    }
}

// MARK: - Private Method

private extension PaymentMethodEditorScreen {

    /// 付款方式編輯表單中的無卡旗標開關
    var cardlessToggle: XCUIElement {
        app.switches[BLAccessibilityID.LookupManagement.paymentMethodCardlessToggle]
    }

    /// 付款方式編輯表單中的銀行匯款旗標開關
    var bankTransferToggle: XCUIElement {
        app.switches[BLAccessibilityID.LookupManagement.paymentMethodBankTransferToggle]
    }

    /// 將旗標開關捲入可點範圍後點擊，並等待值翻轉
    ///
    /// - Parameters:
    ///   - flag: 要點擊的旗標開關
    ///   - label: 旗標名稱，用於失敗訊息
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 開關值無法讀取、無法點擊或點擊後未翻轉時丟出測試錯誤
    func toggle(
        _ flag: XCUIElement,
        label: String,
        file: StaticString,
        line: UInt
    ) throws(UITestError) {
        try reveal(flag, file: file, line: line)
        guard let previousValue = flag.value as? String else {
            try app.stopWithDiagnostics("\(label)旗標開關目前沒有可讀取的值", file: file, line: line)
        }
        try flag.switches.firstMatch.tapAfterWaiting(in: app, file: file, line: line)
        guard Polling().wait(timeout: 5, until: { (flag.value as? String) != previousValue }) else {
            try app.stopWithDiagnostics("點擊後\(label)旗標開關值未翻轉", file: file, line: line)
        }
    }

    /// 將旗標開關捲入可點範圍
    ///
    /// - Parameters:
    ///   - flag: 要露出的旗標開關
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 開關無法捲入可點範圍時丟出測試錯誤
    func reveal(_ flag: XCUIElement, file: StaticString, line: UInt) throws(UITestError) {
        if flag.waitUntilHittable() {
            return
        }
        try app.scrollToHittable(
            flag,
            within: rootElement,
            file: file,
            line: line
        )
    }
}
