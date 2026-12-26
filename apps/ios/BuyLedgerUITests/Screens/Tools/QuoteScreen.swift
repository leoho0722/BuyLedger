//
//  QuoteScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// 報價試算頁的 Page Object
@MainActor
struct QuoteScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension QuoteScreen {

    /// 商品本金輸入欄位
    var principalField: XCUIElement {
        app.textFields[BLAccessibilityID.Quote.principalField].firstMatch
    }

    /// 當地運費輸入欄位
    var localShippingField: XCUIElement {
        app.textFields[BLAccessibilityID.Quote.localShippingField].firstMatch
    }

    /// 目標毛利率輸入欄位
    var targetMarginField: XCUIElement {
        app.textFields[BLAccessibilityID.Quote.targetMarginField].firstMatch
    }

    /// 訂單來源選擇列，整列是一個按鈕
    var orderSourceRow: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.Quote.orderSourceRow]
    }

    /// 付款方式選擇列，尚未選訂單來源時停用
    var paymentMethodRow: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.Quote.paymentMethodRow]
    }

    /// 加入費用按鈕，開啟費用項目選擇器
    var addFeeButton: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.Quote.addFeeButton]
    }

    /// 可用比例用盡時顯示的毛利上限說明
    var marginLimitMessage: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.Quote.marginLimitMessage]
    }
}

// MARK: - Internal Method

extension QuoteScreen {

    /// 從更多分頁導到報價頁，等待輸入區或狀態橫幅就緒
    ///
    /// 建議售價卡在輸入區與費用列之下，英文版面可能落在分頁列後方，不作為就緒判定
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 報價頁的 Page Object
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func open(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) -> Self {
        let root = RootNavigationScreen(app: app)
        try root.goToMore(file: file, line: line)

        let entry = app.descendants(matching: .any)[BLAccessibilityID.More.row(.quote)]
        try entry.tapAfterWaiting(in: app, file: file, line: line)

        try root.requireForeground(
            identifiers: [
                BLAccessibilityID.Quote.currencyPickerButton,
                BLAccessibilityID.Quote.statusBanner,
            ],
            message: "報價工具前景內容未就緒",
            file: file,
            line: line
        )
        return self
    }

    /// 露出指定欄位後點左側取得焦點，保留當前鍵盤供直接換欄測試
    ///
    /// - Parameters:
    ///   - field: 要取得焦點的報價輸入欄位
    ///   - dx: 欄位內點擊位置的水平比例
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func focusFieldFromLeft(
        _ field: XCUIElement,
        dx: CGFloat = 0.04,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        if !field.isHittableOnScreen {
            try app.scrollToHittable(
                field,
                within: rootElement,
                file: file,
                line: line
            )
        }
        try field.tapLeftToFocus(
            in: app,
            dx: dx,
            file: file,
            line: line
        )
    }

    /// 透過共用數字鍵盤流程，收起指定欄位的鍵盤或 Popover
    ///
    /// - Parameters:
    ///   - field: 目前持有數字鍵盤焦點的報價欄位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func dismissKeyboard(
        for field: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try field.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 開啟來源幣別選擇器並等待選擇器就緒
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的幣別選擇器
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func openCurrencyPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        let button = app.descendants(matching: .any)[BLAccessibilityID.Quote.currencyPickerButton]
        return try presentPicker(from: button, file: file, line: line)
    }

    /// 開啟訂單來源選擇器並等待選擇器就緒，選擇器不提供新增
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的訂單來源選擇器
    /// - Throws: 選擇列無法點擊或選擇器未就緒時丟出測試錯誤
    @discardableResult
    func openOrderSourcePicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        try presentPicker(from: orderSourceRow, file: file, line: line)
    }

    /// 開啟付款方式選擇器並等待選擇器就緒，選擇器只列目前訂單來源接受的付款方式
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的付款方式選擇器
    /// - Throws: 選擇列停用、無法點擊或選擇器未就緒時丟出測試錯誤
    func openPaymentMethodPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        try presentPicker(from: paymentMethodRow, file: file, line: line)
    }

    /// 點加入費用開啟費用項目選擇器，選定指定名稱的項目後加入費用清單
    ///
    /// - Parameters:
    ///   - name: 要加入的費用項目名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 加入按鈕無法點擊、選擇器未就緒或選項不存在時丟出測試錯誤
    func addFeeItem(
        named name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let picker = try openFeeItemPicker(file: file, line: line)
        try picker.selectOption(name, file: file, line: line)
    }

    /// 點加入費用開啟費用項目選擇器並等待選擇器就緒，選擇器只列尚未加入的費用項目
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的費用項目選擇器
    /// - Throws: 加入按鈕無法點擊或選擇器未就緒時丟出測試錯誤
    func openFeeItemPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        try presentPicker(from: addFeeButton, file: file, line: line)
    }

    /// 等待報價頁顯示載入中
    ///
    /// - Parameter timeout: 等待載入指示器出現的秒數
    /// - Returns: 載入指示器是否在逾時前出現
    func waitForLoading(timeout: TimeInterval = 10) -> Bool {
        app.descendants(matching: .any)[BLAccessibilityID.Quote.loading]
            .waitForExistence(timeout: timeout)
    }

    /// 等待報價頁顯示載入失敗
    ///
    /// - Parameter timeout: 等待失敗訊息出現的秒數
    /// - Returns: 載入失敗訊息是否在逾時前出現
    func waitForLoadFailure(timeout: TimeInterval = 10) -> Bool {
        app.descendants(matching: .any)[BLAccessibilityID.Quote.loadFailure]
            .waitForExistence(timeout: timeout)
    }

    /// 點報價頁載入失敗分支的重試按鈕
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 重試按鈕無法點擊時丟出測試錯誤
    func tapRetry(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.Quote.retryButton]
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 填入商品本金後收起數字鍵盤
    ///
    /// - Parameters:
    ///   - amount: 要輸入的本金字串
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typePrincipal(
        _ amount: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.Quote.principalField]
        try app.scrollToHittable(
            field,
            within: rootElement,
            file: file,
            line: line
        )
        try field.clearAndType(
            amount,
            in: app,
            file: file,
            line: line
        )
        try field.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 清空目標毛利欄後輸入百分比並收起數字鍵盤
    ///
    /// - Parameters:
    ///   - value: 要輸入的毛利百分比字串，例如 `93` 代表 93%
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typeTargetMargin(
        _ value: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = targetMarginField
        try app.scrollToHittable(
            field,
            within: rootElement,
            file: file,
            line: line
        )
        try field.clearAndType(
            value,
            in: app,
            file: file,
            line: line
        )
        try field.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 清空本金欄後輸入文字並保留鍵盤焦點
    ///
    /// - Parameters:
    ///   - amount: 要輸入的本金字串
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func replacePrincipalKeepingKeyboard(
        _ amount: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.Quote.principalField]
        try app.scrollToHittable(
            field,
            within: rootElement,
            file: file,
            line: line
        )
        try field.clearAndType(
            amount,
            in: app,
            file: file,
            line: line
        )
    }

    /// 判定本金欄是否取得鍵盤焦點
    ///
    /// - Returns: 本金欄是否為鍵盤焦點
    func isPrincipalFieldFocused() -> Bool {
        principalField.hasKeyboardFocus
    }

    /// 續打本金欄文字，呼叫端需先確認焦點，續打時不點擊
    ///
    /// - Parameter text: 要續打的文字
    func appendPrincipal(_ text: String) {
        let field = app.textFields[BLAccessibilityID.Quote.principalField]
        field.typeText(text)
    }

    /// 收起本金欄的數字鍵盤
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func dismissPrincipalKeyboard(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.Quote.principalField]
        try field.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 讀取當地運費欄目前的文字值，元素不存在或值不是字串時為缺值
    ///
    /// - Parameter timeout: 等待欄位出現的秒數
    /// - Returns: 當地運費欄的文字值；元素不存在或值不是字串時為 `nil`
    func localShippingFieldValue(timeout: TimeInterval = 10) -> String? {
        let field = localShippingField
        guard field.waitForExistence(timeout: timeout) else {
            return nil
        }
        return field.value as? String
    }

    /// 讀取以費用名稱定位的數值欄目前的文字值，元素不存在或值不是字串時為缺值
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - timeout: 等待欄位出現的秒數
    /// - Returns: 費用數值欄的文字值；元素不存在或值不是字串時為 `nil`
    func feeValueFieldValue(named name: String, timeout: TimeInterval = 10) -> String? {
        let field = feeValueField(named: name)
        guard field.waitForExistence(timeout: timeout) else {
            return nil
        }
        return field.value as? String
    }

    /// 以費用名稱定位費用列的數值欄，以 identifier 前綴加名稱查詢
    ///
    /// - Parameter name: 費用名稱
    /// - Returns: 對應費用的數值欄元素，不存在時元素的 `exists` 為 `false`
    func feeValueField(named name: String) -> XCUIElement {
        element(withIdentifierPrefix: BLAccessibilityID.Quote.feeValueField(name))
    }

    /// 讀取訂單來源列合併朗讀的文字，列標題與目前選定的來源都在內
    ///
    /// - Parameter timeout: 等待選擇列出現的秒數
    /// - Returns: 訂單來源列的合併文字；元素不存在時為 `nil`
    func orderSourceRowText(timeout: TimeInterval = 10) -> String? {
        let row = orderSourceRow
        guard row.waitForExistence(timeout: timeout) else {
            return nil
        }
        return row.combinedText
    }

    /// 讀取付款方式列合併朗讀的文字，列標題與目前選定的付款方式都在內
    ///
    /// - Parameter timeout: 等待選擇列出現的秒數
    /// - Returns: 付款方式列的合併文字；元素不存在時為 `nil`
    func paymentMethodRowText(timeout: TimeInterval = 10) -> String? {
        let row = paymentMethodRow
        guard row.waitForExistence(timeout: timeout) else {
            return nil
        }
        return row.combinedText
    }

    /// 讀取建議售價 hero 卡的 accessibility value
    ///
    /// - Parameter timeout: 等待結果出現的秒數
    /// - Returns: 建議售價的 accessibility value；元素不存在時為 `nil`
    func suggestedPriceValue(timeout: TimeInterval = 10) -> String? {
        // 合併朗讀卡片在 XCUITest 歸為 `staticText`，故以 `any` 查詢
        let element = app.descendants(matching: .any)[BLAccessibilityID.Quote.suggestedPriceValue]
        guard element.waitForExistence(timeout: timeout) else {
            return nil
        }
        return element.value as? String
    }

    /// 讀取毛利上限說明的文字，說明不存在時為缺值
    ///
    /// - Parameter timeout: 等待說明出現的秒數
    /// - Returns: 毛利上限說明的文字；元素不存在時為 `nil`
    func marginLimitMessageLabel(timeout: TimeInterval = 10) -> String? {
        let message = marginLimitMessage
        guard message.waitForExistence(timeout: timeout) else {
            return nil
        }
        return message.label
    }

    /// 等待毛利上限說明消失，代表可用比例已恢復、說明已收起
    ///
    /// - Parameter timeout: 等待說明消失的秒數
    /// - Returns: 說明是否在逾時前消失
    func waitForMarginLimitMessageDisappearance(timeout: TimeInterval = 10) -> Bool {
        marginLimitMessage.waitForDisappearance(timeout: timeout)
    }

    /// 讀取來源幣別按鈕的 ISO 代碼
    ///
    /// - Parameter timeout: 等待幣別按鈕出現的秒數
    /// - Returns: 來源幣別代碼；元素不存在時為 `nil`
    func sourceCurrencyCode(timeout: TimeInterval = 10) -> String? {
        let element = app.descendants(matching: .any)[BLAccessibilityID.Quote.currencyPickerButton]
        guard element.waitForExistence(timeout: timeout) else {
            return nil
        }
        return element.value as? String
    }

    /// 讀取本金欄目前的文字值
    ///
    /// - Parameter timeout: 等待欄位出現的秒數
    /// - Returns: 本金欄的文字值；元素不存在或值不是字串時為 `nil`
    func principalFieldValue(timeout: TimeInterval = 10) -> String? {
        let field = app.textFields[BLAccessibilityID.Quote.principalField]
        guard field.waitForExistence(timeout: timeout) else {
            return nil
        }
        return field.value as? String
    }
}

// MARK: - ScreenProtocol

extension QuoteScreen: ScreenProtocol {

    /// 報價頁捲動容器的識別碼，取自 `BLAccessibilityID.Quote.root`
    var rootIdentifier: String {
        BLAccessibilityID.Quote.root
    }
}

// MARK: - Private Method

private extension QuoteScreen {

    /// 露出選擇列後點擊，等選擇器就緒後回傳
    ///
    /// - Parameters:
    ///   - row: 要點擊以開啟選擇器的列或按鈕
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的選擇器
    /// - Throws: 列無法點擊或選擇器未就緒時丟出測試錯誤
    func presentPicker(
        from row: XCUIElement,
        file: StaticString,
        line: UInt
    ) throws(UITestError) -> OptionPickerScreen {
        if !row.isHittableOnScreen {
            try app.scrollToHittable(
                row,
                within: rootElement,
                file: file,
                line: line
            )
        }
        try row.tapAfterWaiting(in: app, file: file, line: line)
        let picker = OptionPickerScreen(app: app)
        try picker.requireReady(file: file, line: line)
        return picker
    }

    /// 以 identifier 前綴查詢第一個符合的元素，供以執行期名稱為鍵的列使用
    ///
    /// - Parameter identifierPrefix: 列的 identifier 前綴，含費用名稱
    /// - Returns: identifier 以前綴開頭的第一個元素
    func element(withIdentifierPrefix identifierPrefix: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", identifierPrefix))
            .firstMatch
    }
}
