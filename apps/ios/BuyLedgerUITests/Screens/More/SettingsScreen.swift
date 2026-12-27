//
//  SettingsScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// 設定頁的 Page Object
@MainActor
struct SettingsScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension SettingsScreen {

    /// 設定頁的預設幣別列
    var defaultCurrencyRow: XCUIElement {
        element(BLAccessibilityID.Settings.defaultCurrencyRow)
    }

    /// 無法取得可選擇的 AI 摘要模型時的說明
    var modelsUnavailableMessage: XCUIElement {
        element(BLAccessibilityID.Settings.aiSummaryModelsUnavailable)
    }

    /// 每月目標金額欄位
    var monthlyGoalField: XCUIElement {
        app.textFields[BLAccessibilityID.Settings.monthlyGoalField].firstMatch
    }
}

// MARK: - Internal Method

extension SettingsScreen {

    /// 從「更多」分頁導到設定頁並等待設定根元素就緒
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的設定頁 Page Object
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func open(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) -> Self {
        try RootNavigationScreen(app: app).goToMore(file: file, line: line)
        // iPhone 上更多根的 CollectionView 可能不可點，故只等存在後再點入口列
        let moreRoot = app.descendants(matching: .any)[BLAccessibilityID.More.root]
        guard moreRoot.waitForExistence(timeout: 10) else {
            try app.stopWithDiagnostics(
                "更多根 identifier「\(BLAccessibilityID.More.root)」逾時仍未出現",
                file: file,
                line: line
            )
        }

        let settingsRow = app.descendants(matching: .any)[BLAccessibilityID.More.row(.settings)]
        // 橫向 iPhone 的更多清單較短，先將下方的設定入口列捲入可點範圍
        if !settingsRow.isHittableOnScreen,
           !app.waitUntilHittableByGentleDrag(settingsRow, within: moreRoot),
           !app.waitUntilHittableByScrolling(settingsRow, within: moreRoot) {
            try app.stopWithDiagnostics("更多清單捲動後仍找不到可點的設定入口列", file: file, line: line)
        }
        try settingsRow.tapAfterWaiting(in: app, file: file, line: line)

        guard waitUntilReady() else {
            try app.stopWithDiagnostics(
                "設定頁根 identifier「\(rootIdentifier)」逾時仍未出現",
                file: file,
                line: line
            )
        }
        return self
    }

    /// 點語言選擇列開啟語言選擇器
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func openLanguagePicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let picker = element(BLAccessibilityID.Settings.languagePicker)
        try picker.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 點預設幣別列並等待幣別選擇器就緒
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的幣別選擇器
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func openDefaultCurrency(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        try defaultCurrencyRow.tapAfterWaiting(in: app, file: file, line: line)
        let picker = OptionPickerScreen(app: app)
        try picker.requireReady(file: file, line: line)
        return picker
    }

    /// 點 AI 摘要的模型列並等待選擇畫面就緒
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的模型選擇畫面
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func openAIModelPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        let row = element(BLAccessibilityID.Settings.aiSummaryModelRow)
        try row.tapAfterWaiting(in: app, file: file, line: line)
        let picker = OptionPickerScreen(app: app)
        try picker.requireReady(file: file, line: line)
        return picker
    }

    /// 等待 AI 摘要的模型列顯示指定的模型
    ///
    /// - Parameters:
    ///   - name: 模型在畫面上的名稱
    ///   - timeout: 等待的秒數
    /// - Returns: 模型列是否在逾時前顯示這個名稱
    func hasAIModel(named name: String, timeout: TimeInterval = 10) -> Bool {
        let row = element(BLAccessibilityID.Settings.aiSummaryModelRow)
        return Polling.wait(timeout: timeout) {
            row.exists && row.value as? String == name
        }
    }

    /// 點重試，重新取得可選擇的 AI 摘要模型
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapModelsRetry(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.Settings.aiSummaryModelsRetryButton]
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 捲到設定頁最底部，找出有沒有資料遷移的入口
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 捲動途中與最底部有沒有出現資料遷移列
    /// - Throws: 捲不到最底部的版本列時丟出測試錯誤
    func hasDataMigrationEntry(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> Bool {
        let row = element(BLAccessibilityID.Settings.dataMigrationRow)
        guard !row.exists else {
            return true
        }
        let versionRow = element(BLAccessibilityID.Settings.versionRow)
        try app.scrollToHittable(versionRow, within: rootElement, file: file, line: line)
        // 入口在版本列下面，再捲一次才會載入
        rootElement.swipeUp()
        return row.exists
    }

    /// 捲動露出資料遷移列後點入，並等待狀態頁就緒
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的資料遷移狀態頁
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func openDataMigration(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> DataMigrationStatusScreen {
        let row = element(BLAccessibilityID.Settings.dataMigrationRow)
        if !row.isHittableOnScreen {
            try app.scrollToHittable(row, within: rootElement, file: file, line: line)
        }
        try row.tapAfterWaiting(in: app, file: file, line: line)
        let status = DataMigrationStatusScreen(app: app)
        try status.requireReady(file: file, line: line)
        return status
    }

    /// 清空每月目標金額欄後輸入新文字，之後鍵盤焦點保留在目標金額欄
    ///
    /// - Parameters:
    ///   - text: 要輸入的文字
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func replaceMonthlyGoal(
        _ text: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.Settings.monthlyGoalField]
        try field.clearAndType(
            text,
            in: app,
            file: file,
            line: line
        )
    }

    /// 續打每月目標金額欄文字，呼叫端需先確認焦點，續打時不點擊
    ///
    /// - Parameter text: 要續打的文字
    func appendMonthlyGoal(_ text: String) {
        let field = app.textFields[BLAccessibilityID.Settings.monthlyGoalField]
        field.typeText(text)
    }

    /// 捲動露出每月目標欄後點欄位左側取得焦點，等鍵盤就位
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func focusMonthlyGoalFromLeft(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = monthlyGoalField
        if !field.isHittableOnScreen {
            try app.scrollToHittable(
                field,
                within: rootElement,
                file: file,
                line: line
            )
        }
        try field.tapLeftToFocus(in: app, file: file, line: line)
    }

    /// 讀取 AI 摘要開關目前的值
    ///
    /// - Returns: 開關的值；元素不存在或值不是字串時為 `nil`
    func aiSummaryValue() -> String? {
        value(ofToggle: BLAccessibilityID.Settings.aiSummaryToggle)
    }

    /// 點 AI 摘要的開關並等待值改變
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 改變後的值
    /// - Throws: 開關無法點擊或點擊後沒有改變時丟出測試錯誤
    func toggleAISummary(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> String? {
        try flipToggle(BLAccessibilityID.Settings.aiSummaryToggle, file: file, line: line)
    }

    /// 讀取收集紀錄的開關目前的值
    ///
    /// - Returns: 開關的值，`1` 是開啟；元素不存在或值不是字串時為 `nil`
    func telemetryValue() -> String? {
        value(ofToggle: BLAccessibilityID.Settings.telemetryToggle)
    }

    /// 點收集紀錄的開關並等待值改變
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 改變後的值
    /// - Throws: 開關無法點擊或點擊後沒有改變時丟出測試錯誤
    func toggleTelemetry(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> String? {
        try flipToggle(BLAccessibilityID.Settings.telemetryToggle, file: file, line: line)
    }

    /// 點選隱私權政策，取得 App 要開啟的網址
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: App 要開啟的網址
    /// - Throws: 連結無法點擊或沒有開啟網址時丟出測試錯誤
    func openPrivacyPolicy(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> String {
        let link = app.links[BLAccessibilityID.Settings.privacyPolicyLink]
        if !link.isHittableOnScreen {
            try app.scrollToHittable(link, within: rootElement, file: file, line: line)
        }
        try link.tapAfterWaiting(in: app, file: file, line: line)
        return try app.openedAddress(file: file, line: line)
    }

    /// 等待金鑰列顯示指定的來源；讀完之前列上顯示「—」
    ///
    /// - Parameter expected: 預期顯示的來源
    /// - Returns: 符合或逾時的當下顯示的來源；元素不存在或值不是字串時為 `nil`
    func aiKeySource(waitingFor expected: String) -> String? {
        let row = app.buttons[BLAccessibilityID.Settings.aiKeyRow]
        _ = Polling.wait(timeout: 10) {
            row.exists && row.value as? String == expected
        }
        return row.exists ? row.value as? String : nil
    }

    /// 點金鑰列並等待自填金鑰的 sheet 就緒
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的自填金鑰 sheet
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func openAIKeyEditor(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> AIKeyEditorScreen {
        let row = app.buttons[BLAccessibilityID.Settings.aiKeyRow]
        if !row.isHittableOnScreen {
            try app.scrollToHittable(row, within: rootElement, file: file, line: line)
        }
        try row.tapAfterWaiting(in: app, file: file, line: line)
        let editor = AIKeyEditorScreen(app: app)
        try editor.requireReady(file: file, line: line)
        return editor
    }

    /// 點返回鍵回到上一層畫面
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func goBack(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        try app.tapUniqueNativeBackButton(file: file, line: line)
    }

    /// 離開設定頁，讓下一次開啟時重新建立內容
    ///
    /// - Parameters:
    ///   - layout: 「更多」分頁目前的版面，由測試以 `moreLayout(in:)` 判定
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 返回鍵或匯率工具無法點擊時丟出測試錯誤
    /// - Note: 清單與詳情並排時設定頁沒有返回鍵，再點一次「設定」也不會重建，所以改開匯率工具取代它
    func leave(
        from layout: XCTestCase.ListDetailLayout,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        switch layout {
        case .compact:
            try goBack(file: file, line: line)

        case .regular:
            try FxScreen(app: app).open(file: file, line: line)
        }
    }

    /// 判定每月目標金額欄是否取得鍵盤焦點
    ///
    /// - Returns: 目標金額欄是否為鍵盤焦點
    func isMonthlyGoalFieldFocused() -> Bool {
        monthlyGoalField.hasKeyboardFocus
    }

    /// 收起每月目標金額欄的數字鍵盤
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func dismissMonthlyGoalKeyboard(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.Settings.monthlyGoalField]
        try field.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 讀取每月目標金額欄目前的文字值
    ///
    /// - Parameter timeout: 等待欄位出現的秒數
    /// - Returns: 目標金額欄的文字值；元素不存在或值不是字串時為 `nil`
    func monthlyGoalFieldValue(timeout: TimeInterval = 10) -> String? {
        let field = app.textFields[BLAccessibilityID.Settings.monthlyGoalField]
        guard field.waitForExistence(timeout: timeout) else {
            return nil
        }
        return field.value as? String
    }
}

// MARK: - ScreenProtocol

extension SettingsScreen: ScreenProtocol {

    /// 設定頁的畫面根 identifier
    var rootIdentifier: String {
        BLAccessibilityID.Settings.root
    }
}

// MARK: - Private Method

private extension SettingsScreen {

    /// 以 identifier 命中畫面上的元素 (不限型別)
    ///
    /// - Parameter identifier: 目標元素的 accessibility identifier
    /// - Returns: 命中的畫面元素
    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    /// 讀取開關目前的值；清單只建立看得到的列，還沒出現時先捲動
    ///
    /// - Parameter identifier: 開關的 accessibility identifier
    /// - Returns: 開關的值；元素不存在或值不是字串時為 `nil`
    func value(ofToggle identifier: String) -> String? {
        let toggle = app.switches[identifier]
        if !toggle.waitForExistence(timeout: 2) {
            _ = app.waitUntilHittableByScrolling(toggle, within: rootElement)
        }
        guard toggle.waitForExistence(timeout: 10) else {
            return nil
        }
        return toggle.value as? String
    }

    /// 點開關並等待值改變
    ///
    /// - Parameters:
    ///   - identifier: 開關的 accessibility identifier
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 改變後的值
    /// - Throws: 開關無法點擊或點擊後沒有改變時丟出測試錯誤
    func flipToggle(
        _ identifier: String,
        file: StaticString,
        line: UInt
    ) throws(UITestError) -> String? {
        let toggle = app.switches[identifier]
        let previousValue = value(ofToggle: identifier)
        if !toggle.isHittableOnScreen {
            try app.scrollToHittable(toggle, within: rootElement, file: file, line: line)
        }
        try toggle.switches.firstMatch.tapAfterWaiting(in: app, file: file, line: line)
        let hasChanged = Polling.wait(timeout: 5) {
            value(ofToggle: identifier) != previousValue
        }
        guard hasChanged else {
            try app.stopWithDiagnostics("點擊後開關沒有改變：\(identifier)", file: file, line: line)
        }
        return value(ofToggle: identifier)
    }
}
