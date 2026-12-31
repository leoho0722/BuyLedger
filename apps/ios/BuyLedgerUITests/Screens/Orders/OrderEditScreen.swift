//
//  OrderEditScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// 訂單編輯表單的 Page Object
@MainActor
struct OrderEditScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension OrderEditScreen {

    /// 可及性樹中符合訂單編輯表單根識別值的元素數量
    var presentedRootCount: Int {
        app.descendants(matching: .any)
            .matching(identifier: BLAccessibilityID.OrderEdit.root)
            .count
    }

    /// 客戶名稱輸入欄位
    var customerField: XCUIElement {
        app.textFields[BLAccessibilityID.OrderEdit.customerField].firstMatch
    }

    /// 客戶名稱欄位目前的可及性值，尚未取得值時為缺值
    var customerValue: String? {
        customerField.value as? String
    }

    /// 客戶名稱欄位是否存在且沒有輸入文字，空欄位的值是空字串或提示文字
    var isCustomerFieldEmpty: Bool {
        guard customerField.exists else {
            return false
        }
        let value = customerValue ?? ""
        return value.isEmpty || value == customerField.placeholderValue
    }

    /// 實付金額輸入欄位
    var chargedAmountField: XCUIElement {
        app.textFields[BLAccessibilityID.OrderEdit.chargedAmountField].firstMatch
    }

    /// 實付金額欄位目前的可及性值，尚未取得值時為缺值
    var chargedAmountValue: String? {
        chargedAmountField.value as? String
    }

    /// 其他成本區的新增費用按鈕，開啟費用項目選擇器
    var addOtherCostButton: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.addOtherCostButton].firstMatch
    }

    /// 品項名稱輸入欄位
    var itemNameField: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.itemNameField].firstMatch
    }

    /// 品項單價輸入欄位
    var itemUnitPriceField: XCUIElement {
        app.textFields[BLAccessibilityID.OrderEdit.itemUnitPriceField].firstMatch
    }

    /// 品項單價欄位目前的可及性值，尚未取得值時為缺值
    var itemUnitPriceValue: String? {
        itemUnitPriceField.value as? String
    }

    /// 訂單備註輸入欄位
    var notesField: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.notesField].firstMatch
    }

    /// 訂單備註欄位目前的可及性值，尚未取得值時為缺值
    var notesValue: String? {
        notesField.value as? String
    }

    /// 無卡折抵輸入欄位
    var cardlessDeductionField: XCUIElement {
        app.textFields[BLAccessibilityID.OrderEdit.cardlessDeductionField].firstMatch
    }

    /// 無卡折抵欄位目前的可及性值，尚未取得值時為缺值
    var cardlessDeductionValue: String? {
        cardlessDeductionField.value as? String
    }

    /// 無卡付款時收款區段底部的計算方式說明
    var cardlessPaymentNote: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.cardlessPaymentNote].firstMatch
    }

    /// 無卡折抵超過實付金額時顯示在收款區段底部的紅字提示
    var cardlessDeductionExceededMessage: XCUIElement {
        app.descendants(matching: .any)[
            BLAccessibilityID.OrderEdit.cardlessDeductionExceededMessage
        ].firstMatch
    }

    /// 無卡補款金額 (TWD) 的輸入欄位
    var cardlessSupplementField: XCUIElement {
        app.textFields[BLAccessibilityID.OrderEdit.cardlessSupplementField].firstMatch
    }

    /// 基本資料區段的訂購日期選擇器
    var orderDatePicker: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.orderDatePicker]
    }

    /// 基本資料區段頁尾的訂購時間戳
    var orderDateTimestamp: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.orderDateTimestamp]
    }
}

// MARK: - Internal Method

extension OrderEditScreen {

    /// 等待儲存按鈕可用
    ///
    /// - Parameter timeout: 等待按鈕可用的秒數
    /// - Returns: 儲存按鈕是否在逾時前可用
    func waitForSaveEnabled(timeout: TimeInterval = 10) -> Bool {
        saveButton.wait(for: NSPredicate(format: "isEnabled == true"), timeout: timeout)
    }

    /// 等待訂單來源列的標籤包含指定文字
    ///
    /// - Parameters:
    ///   - text: 標籤應包含的文字
    ///   - timeout: 等待標籤更新的秒數
    /// - Returns: 來源列標籤是否在逾時前包含指定文字
    func waitForSourceLabel(containing text: String, timeout: TimeInterval = 10) -> Bool {
        sourceRow.wait(for: NSPredicate(format: "label CONTAINS %@", text), timeout: timeout)
    }

    /// 等待付款方式列的標籤包含指定文字
    ///
    /// - Parameters:
    ///   - text: 標籤應包含的文字
    ///   - timeout: 等待標籤更新的秒數
    /// - Returns: 付款方式列標籤是否在逾時前包含指定文字
    func waitForPaymentLabel(containing text: String, timeout: TimeInterval = 10) -> Bool {
        paymentRow(matching: .button).wait(
            for: NSPredicate(format: "label CONTAINS %@", text),
            timeout: timeout
        )
    }

    /// 等待商品類別列的標籤包含指定文字
    ///
    /// - Parameters:
    ///   - text: 標籤應包含的文字
    ///   - timeout: 等待標籤更新的秒數
    /// - Returns: 商品類別列標籤是否在逾時前包含指定文字
    func waitForCategoryLabel(containing text: String, timeout: TimeInterval = 10) -> Bool {
        categoryRow.wait(for: NSPredicate(format: "label CONTAINS %@", text), timeout: timeout)
    }

    /// 等待對帳狀態列的標籤包含指定文字
    ///
    /// - Parameters:
    ///   - text: 標籤應包含的文字
    ///   - timeout: 等待標籤更新的秒數
    /// - Returns: 對帳狀態列標籤是否在逾時前包含指定文字
    func waitForReconciliationLabel(containing text: String, timeout: TimeInterval = 10) -> Bool {
        reconciliationRow.wait(
            for: NSPredicate(format: "label CONTAINS %@", text),
            timeout: timeout
        )
    }

    /// 等待幣別列出現後讀取 ISO 幣別代碼
    ///
    /// - Returns: 幣別列的可及性值；找不到列或讀不到值時為缺值
    func currencyCode() -> String? {
        let row = app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.currencyRow]
            .firstMatch
        guard row.waitForExistence(timeout: 10) else {
            return nil
        }
        return row.value as? String
    }

    /// 清空並填入客戶名稱
    ///
    /// - Parameters:
    ///   - name: 要填入的客戶名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typeCustomerName(
        _ name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.OrderEdit.customerField]
        guard waitForFormElement(field, isSwipingUp: false) else {
            try app.stopWithDiagnostics("捲到頂端或達 8 次上限後仍找不到可點的客戶名稱欄位", file: file, line: line)
        }
        try field.clearAndType(
            name,
            in: app,
            file: file,
            line: line
        )
    }

    /// 點客戶名稱欄後按 return 收起鍵盤
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    /// - Note: 會先點客戶名稱欄，和欄位沒有焦點就直接返回的 `dismissCustomerKeyboard(file:line:)` 不同
    func pressReturnInCustomerField(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.OrderEdit.customerField]
        try field.tapAfterWaiting(in: app, file: file, line: line)
        try field.dismissKeyboardByReturn(in: app, file: file, line: line)
    }

    /// 先解除原有焦點再點客戶欄左側，保留文字供聚焦行為測試
    ///
    /// - Parameters:
    ///   - dx: 客戶欄內點擊位置的水平比例
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func focusCustomerFromLeft(
        dx: CGFloat = 0.04,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try dismissCustomerKeyboard(file: file, line: line)
        guard waitForFormElement(customerField, isSwipingUp: false) else {
            try app.stopWithDiagnostics("找不到可點擊的客戶名稱欄位", file: file, line: line)
        }
        try customerField.tapLeftToFocus(
            in: app,
            dx: dx,
            file: file,
            line: line
        )
    }

    /// 捲動露出欄位後點欄位左側取得焦點，等鍵盤就位；欄位已取得焦點時再次點左側，不先收鍵盤
    ///
    /// - Parameters:
    ///   - field: 要取得焦點的欄位
    ///   - isSwipingUp: 欄位在畫面下方時為真，向上捲動尋找
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func focusFromLeft(
        _ field: XCUIElement,
        isSwipingUp: Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let isRevealed = isSwipingUp
            ? waitForFormElementGently(field)
            : waitForFormElement(field, isSwipingUp: false)
        guard isRevealed else {
            try app.stopWithDiagnostics("找不到可點擊的欄位", file: file, line: line)
        }
        try field.tapLeftToFocus(in: app, file: file, line: line)
    }

    /// 鍵盤升起前把欄位慢速拖到表單上半部，讓欄位取得焦點後不被鍵盤蓋住，可以再次點擊
    ///
    /// - Parameters:
    ///   - field: 要移動的欄位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 欄位、鍵盤或必要框線未就緒時丟出測試錯誤
    func moveFieldToUpperForm(
        _ field: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        guard waitForFormElementGently(field),
              let fieldFrame = field.snapshotFrame,
              let formFrame = rootElement.snapshotFrame else {
            try app.stopWithDiagnostics("找不到可拖曳到表單上半部的欄位", file: file, line: line)
        }
        let targetY = formFrame.minY + formFrame.height * 0.3
        if fieldFrame.midY > targetY {
            // 從左緣起拖，避開右側輸入欄
            let origin = rootElement.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0))
            let start = origin.withOffset(CGVector(dx: 0, dy: fieldFrame.midY - formFrame.minY))
            let end = origin.withOffset(CGVector(dx: 0, dy: targetY - formFrame.minY))
            start.press(
                forDuration: 0.05,
                thenDragTo: end,
                withVelocity: .slow,
                thenHoldForDuration: 0.2
            )
        }
        guard field.waitUntilStableAndHittable(timeout: 5) else {
            try app.stopWithDiagnostics("拖曳後欄位框線未穩定或仍不可點", file: file, line: line)
        }
    }

    /// 捲動露出備註後點第一行上方的左側，等待欄位取得鍵盤焦點
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 欄位、鍵盤或必要框線未就緒時丟出測試錯誤
    func focusNotesFromFirstLine(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = notesField
        guard waitForFormElementGently(field) else {
            try app.stopWithDiagnostics("找不到可點擊的備註欄位", file: file, line: line)
        }
        try field.focusFromFirstLine(in: app, file: file, line: line)
    }

    /// 開啟訂單來源選擇器
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的目的地 Page Object
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func openSourcePicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        return try tapPickerRow(sourceRow, file: file, line: line)
    }

    /// 開啟商品類別選擇器
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的目的地 Page Object
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func openCategoryPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        return try tapPickerRow(categoryRow, file: file, line: line)
    }

    /// 開啟付款方式選擇器
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的目的地 Page Object
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func openPaymentPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        return try tapPickerRow(paymentRow(), file: file, line: line)
    }

    /// 開啟對帳狀態選擇器，只有付款方式是銀行匯款時才有這一列
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的目的地 Page Object
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func openReconciliationPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        return try tapPickerRow(reconciliationRow, file: file, line: line)
    }

    /// 露出付款方式列供讀取狀態，不點擊
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 付款方式列捲動後仍不在表單內時丟出測試錯誤
    /// - Note: 停用的列不保證回報可點，改以框線落在表單內判斷已露出
    func revealPaymentRow(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let row = paymentRow(matching: .button)
        guard revealInForm(row, isSearchingAboveFirst: true, isRequiringHittable: false) else {
            try app.stopWithDiagnostics("捲動後仍找不到付款方式列", file: file, line: line)
        }
    }

    /// 判定付款方式列目前是否可點
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 付款方式列是否可點；沒有選訂單來源時為停用
    /// - Throws: 付款方式列逾時仍不存在時丟出測試錯誤
    func isPaymentRowEnabled(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> Bool {
        let row = paymentRow(matching: .button)
        if !row.waitForExistence(timeout: 10) {
            let paymentRowID = BLAccessibilityID.OrderEdit.paymentRow
            try app.stopWithDiagnostics(
                "找不到 identifier 為 \(paymentRowID) 的付款方式列",
                file: file,
                line: line
            )
        }

        return row.isEnabled
    }

    /// 開啟幣別選擇器
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的目的地 Page Object
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func openCurrencyPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        let customerField = app.textFields[BLAccessibilityID.OrderEdit.customerField]
        let keyboard = app.keyboards.firstMatch
        if keyboard.exists {
            customerField.typeText(XCUIKeyboardKey.return.rawValue)
            if !keyboard.waitForDisappearance(timeout: 5) {
                try app.stopWithDiagnostics("訂單編輯的文字鍵盤未能收起", file: file, line: line)
            }
        }

        let row = app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.currencyRow]
        if !row.waitForExistence(timeout: 10) {
            try app.stopWithDiagnostics("找不到幣別選擇列", file: file, line: line)
        }

        return try tapPickerRow(row, file: file, line: line)
    }

    /// 收起客戶欄鍵盤並露出實付金額欄後，只點欄位左側取得焦點
    ///
    /// - Parameters:
    ///   - dx: 金額欄內點擊位置的水平比例
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func focusChargedAmountFromLeft(
        dx: CGFloat = 0.04,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try dismissCustomerKeyboard(file: file, line: line)
        guard app.waitUntilFullyVisibleByGentleDrag(chargedAmountField, within: rootElement) else {
            try app.stopWithDiagnostics("收起客戶鍵盤並捲動後，實付金額欄仍未完整露出", file: file, line: line)
        }
        try chargedAmountField.tapLeftToFocus(
            in: app,
            dx: dx,
            file: file,
            line: line
        )
    }

    /// 客戶欄持有焦點時送出 return，等待文字鍵盤與焦點都解除
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 欄位、鍵盤或必要框線未就緒時丟出測試錯誤
    func dismissCustomerKeyboard(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = customerField
        guard field.waitForExistence(timeout: 5) else {
            try app.stopWithDiagnostics("找不到客戶名稱欄位，無法準備聚焦測試", file: file, line: line)
        }
        guard field.hasKeyboardFocus else {
            return
        }
        try field.dismissKeyboardByReturn(in: app, file: file, line: line)
        let hasDismissed = Polling().wait(timeout: 5) {
            !app.keyboards.firstMatch.exists
                && !app.isNumericPopoverPresented
                && !field.hasKeyboardFocus
        }
        guard hasDismissed else {
            try app.stopWithDiagnostics("送出客戶名稱後文字鍵盤或焦點仍未解除", file: file, line: line)
        }
    }

    /// 填入客戶實付金額
    ///
    /// - Parameters:
    ///   - amount: 要填入的金額文字
    ///   - shouldDismissKeyboard: 是否在輸入後收起數字鍵盤
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func typeChargedAmount(
        _ amount: String,
        shouldDismissKeyboard: Bool = true,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.OrderEdit.chargedAmountField]
        // 使用預設拖曳範圍，避免 iPhone 找不到可點擊位置
        // 須完整落在表單可見範圍內才點擊，只露出底緣時點擊未能聚焦
        if !app.waitUntilFullyVisibleByGentleDrag(field, within: rootElement) {
            // XCTest 的第一次點擊會觸發原生 scroll-to-focus
            // 之後才由 `clearAndType` 輸入
            guard field.waitForExistence(timeout: 5) else {
                try app.stopWithDiagnostics("找不到實付金額欄位，無法使用原生聚焦備援", file: file, line: line)
            }
            field.tap()
        }
        try field.requireHittable(
            in: app,
            timeout: 10,
            file: file,
            line: line
        )
        try field.clearAndType(
            amount,
            in: app,
            file: file,
            line: line
        )
        if shouldDismissKeyboard {
            try field.dismissNumericKeyboard(in: app, file: file, line: line)
        }
    }

    /// 收起實付金額欄的數字鍵盤
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func dismissChargedAmountKeyboard(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = app.textFields[BLAccessibilityID.OrderEdit.chargedAmountField]
        try field.dismissNumericKeyboard(in: app, file: file, line: line)
    }

    /// 讀取以費用名稱定位的數值欄目前的文字值，元素不存在或值不是字串時為缺值
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - timeout: 等待欄位出現的秒數
    /// - Returns: 費用數值欄的文字值；元素不存在或值不是字串時為 `nil`
    func feeValue(named name: String, timeout: TimeInterval = 10) -> String? {
        let field = feeValueField(named: name)
        guard field.waitForExistence(timeout: timeout) else {
            return nil
        }
        return field.value as? String
    }

    /// 從其他成本區的新增費用選擇器選定指定名稱的費用項目
    ///
    /// - Parameters:
    ///   - name: 要加入的費用項目名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 新增費用按鈕無法露出、選擇器未就緒或選項不存在時丟出測試錯誤
    func addOtherCost(
        named name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let picker = try openFeeItemPicker(file: file, line: line)
        try picker.selectOption(name, file: file, line: line)
    }

    /// 點其他成本區的新增費用，開啟只列尚未在訂單上的費用項目選擇器
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的費用項目選擇器
    /// - Throws: 新增費用按鈕無法露出或選擇器未就緒時丟出測試錯誤
    func openFeeItemPicker(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        let button = addOtherCostButton
        guard revealInForm(button) else {
            try app.stopWithDiagnostics("捲動後仍找不到可點的新增費用按鈕", file: file, line: line)
        }
        return try tapPickerRow(button, file: file, line: line)
    }

    /// 向左滑動指定費用列並點刪除，長滑動直接觸發刪除時不再點刪除鈕
    ///
    /// - Parameters:
    ///   - name: 要刪除的費用名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 費用列無法露出或刪除鈕無法點擊時丟出測試錯誤
    /// - Note: 不等待列消失，由呼叫端確認
    func deleteFee(
        named name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try revealFee(named: name, file: file, line: line)
        feeRow(named: name).swipeLeft()
        let deleteButton = element(
            withIdentifierPrefix: BLAccessibilityID.OrderEdit.feeDeleteButton(name)
        )
        guard deleteButton.waitForExistence(timeout: 2) else {
            return
        }
        try deleteButton.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 露出費用列的數值欄後拖到表單下半部，讓緊接在上方的列也落在畫面內，供確認上方的費用列已移除
    ///
    /// - Parameters:
    ///   - name: 作為基準、仍在表單內的費用名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 數值欄無法露出，或拖曳後上方的列仍未落在畫面內時丟出測試錯誤
    /// - Note: 惰性表單畫面外的列不在可及性樹上，上方的列沒有露出就確認它不存在會誤判通過
    func revealFeeWithRowsAbove(
        named name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try revealFee(named: name, file: file, line: line)
        let field = feeValueField(named: name)
        let container = rootElement
        var dragCount = 0
        while !hasRowsAboveInView(field), dragCount < 5 {
            // 從左緣起拖，避開右側輸入欄；內容往下移讓上方的列進入畫面
            let start = container.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.25))
            let end = container.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.45))
            start.press(forDuration: 0.1, thenDragTo: end)
            dragCount += 1
        }
        guard hasRowsAboveInView(field), field.waitUntilStableAndHittable(timeout: 2) else {
            try app.stopWithDiagnostics("費用「\(name)」的數值欄上方的列沒有確實落在畫面內", file: file, line: line)
        }
    }

    /// 露出費用列的數值欄並等框線穩定，供讀值或後續聚焦，不點擊
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 數值欄捲動後仍不在表單內或框線未穩定時丟出測試錯誤
    func revealFee(
        named name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = feeValueField(named: name)
        guard revealInForm(field), field.waitUntilStableAndHittable(timeout: 2) else {
            try app.stopWithDiagnostics("費用「\(name)」的數值欄未能完整露出並保持穩定", file: file, line: line)
        }
    }

    /// 以費用名稱定位費用列的數值欄，以 identifier 前綴加名稱查詢
    ///
    /// - Parameter name: 費用名稱
    /// - Returns: 對應費用的數值欄元素，不存在時元素的 `exists` 為 `false`
    func feeValueField(named name: String) -> XCUIElement {
        element(
            withIdentifierPrefix: BLAccessibilityID.OrderEdit.feeValueField(name),
            type: .textField
        )
    }

    /// 以費用名稱定位費用列，以 identifier 前綴加名稱查詢
    ///
    /// - Parameter name: 費用名稱
    /// - Returns: 對應費用的列元素，不存在時元素的 `exists` 為 `false`
    func feeRow(named name: String) -> XCUIElement {
        element(withIdentifierPrefix: BLAccessibilityID.OrderEdit.feeRow(name))
    }

    /// 長按客戶名稱欄叫出系統文字選單
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 客戶名稱欄框線未穩定或仍不可點時丟出測試錯誤
    /// - Note: 不等待選單出現，由 `tapTextMenuItem` 等待要點的項目
    func openCustomerTextMenu(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = customerField
        guard field.waitUntilStableAndHittable(timeout: 5) else {
            try app.stopWithDiagnostics("長按前客戶名稱欄框線未穩定或仍不可點", file: file, line: line)
        }
        field.press(forDuration: 1.2)
    }

    /// 點系統文字選單的指定項目
    ///
    /// - Parameters:
    ///   - label: 項目的顯示文字，系統項目沒有 App 可指定的 identifier
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 選單項目沒有出現或不可點時丟出測試錯誤
    func tapTextMenuItem(
        _ label: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let item = app.menuItems[label].firstMatch
        guard item.waitUntilHittable(timeout: 10) else {
            try app.stopWithDiagnostics("系統文字選單沒有可點的「\(label)」", file: file, line: line)
        }
        try item.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 指定序位的照片縮圖
    ///
    /// - Parameter index: 照片縮圖的序位
    /// - Returns: 對應的縮圖元素，不存在時元素的 `exists` 為 `false`
    func photoThumbnail(index: Int) -> XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.photoThumbnail(index: index)]
    }

    /// 取得指定序位照片縮圖右上角的刪除鈕
    ///
    /// - Parameter index: 照片的序位
    /// - Returns: 對應的刪除鈕
    func photoDeleteButton(index: Int) -> XCUIElement {
        app.buttons[BLAccessibilityID.OrderEdit.photoDeleteButton(index: index)].firstMatch
    }

    /// 以慢速拖曳把指定序位的照片縮圖捲進表單可見範圍，不點擊
    ///
    /// - Parameters:
    ///   - index: 照片縮圖的序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 捲動後照片縮圖仍不可點時丟出測試錯誤
    /// - Note: 不用整頁滑動，避免鍵盤顯示中時把聚焦的欄位帶出畫面
    func revealPhotoThumbnail(
        index: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let thumbnail = photoThumbnail(index: index)
        guard revealInForm(thumbnail), thumbnail.waitUntilStableAndHittable(timeout: 2) else {
            try app.stopWithDiagnostics("捲動後仍找不到可點的照片縮圖", file: file, line: line)
        }
    }

    /// 點指定序位照片縮圖右上角的刪除鈕
    ///
    /// - Parameters:
    ///   - index: 照片的序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 刪除鈕不存在或不可點時丟出測試錯誤
    /// - Note: 不等待照片移除，由呼叫端確認
    func tapPhotoDeleteButton(
        index: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let button = photoDeleteButton(index: index)
        guard button.waitUntilHittable(timeout: 10) else {
            try app.stopWithDiagnostics("找不到可點的照片刪除鈕", file: file, line: line)
        }
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 捲到照片區並點指定序位的照片縮圖，開啟照片檢視器
    ///
    /// - Parameters:
    ///   - index: 照片縮圖的序位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的目的地 Page Object
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func tapPhotoThumbnail(
        index: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> PhotoViewerScreen {
        let thumbnail = photoThumbnail(index: index)
        if !waitForFormElement(thumbnail, isSwipingUp: true),
           !app.waitUntilHittableByScrolling(thumbnail, within: rootElement) {
            try app.stopWithDiagnostics("捲到照片區底端或達上限後仍找不到可點的照片縮圖", file: file, line: line)
        }
        try thumbnail.tapAfterWaiting(in: app, file: file, line: line)
        let screen = PhotoViewerScreen(app: app)
        try screen.requireReady(file: file, line: line)
        return screen
    }

    /// 判定工具列的取消目前是否可用
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 取消按鈕是否可用
    /// - Throws: 取消按鈕逾時仍不存在時丟出測試錯誤
    func isCancelEnabled(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> Bool {
        let button = app.buttons[BLAccessibilityID.OrderEdit.cancelButton]
        if !button.waitForExistence(timeout: 10) {
            try app.stopWithDiagnostics("找不到訂單表單的取消按鈕", file: file, line: line)
        }
        return button.isEnabled
    }

    /// 判定儲存按鈕目前是否可用
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 儲存按鈕是否可用
    /// - Throws: 儲存按鈕逾時仍不存在時丟出測試錯誤
    func isSaveEnabled(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> Bool {
        let button = saveButton
        if !button.waitForExistence(timeout: 10) {
            let saveButtonID = BLAccessibilityID.OrderEdit.saveButton
            try app.stopWithDiagnostics(
                "找不到 identifier 為 \(saveButtonID) 的儲存按鈕",
                file: file,
                line: line
            )
        }

        return button.isEnabled
    }

    /// 露出付款區段的欄位或檢核訊息供讀值或後續聚焦，捲動本身不點欄位
    ///
    /// - Parameters:
    ///   - field: 實付、無卡折抵、無卡補款欄位或區段底部的檢核訊息
    ///   - isSwipingUp: 是否向上滑動，由表單上方向下尋找欄位
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func revealPaymentField(
        _ field: XCUIElement,
        isSwipingUp: Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let hasRevealed: Bool
        if isSwipingUp {
            hasRevealed = waitForFormElementGently(field)
        } else {
            hasRevealed = app.waitUntilFullyVisibleByGentleDrag(
                field,
                within: rootElement,
                startY: 0.3,
                endY: 0.5
            )
        }
        guard hasRevealed, field.waitUntilStableAndHittable(timeout: 2) else {
            try app.stopWithDiagnostics("付款區段的欄位或檢核訊息未能完整露出並保持穩定", file: file, line: line)
        }
    }

    /// 點工具列的儲存
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapSave(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = saveButton
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 點工具列的取消
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapCancel(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.OrderEdit.cancelButton]
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension OrderEditScreen: ScreenProtocol {

    /// 編輯表單捲動容器的識別碼，取自 `BLAccessibilityID.OrderEdit.root`
    var rootIdentifier: String {
        BLAccessibilityID.OrderEdit.root
    }
}

// MARK: - Private Method

private extension OrderEditScreen {

    /// 表單工具列的儲存按鈕
    var saveButton: XCUIElement {
        app.buttons[BLAccessibilityID.OrderEdit.saveButton]
    }

    /// 訂單來源選擇列，供點擊與標籤等待共用
    var sourceRow: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.sourceRow]
    }

    /// 商品類別選擇列，供點擊與標籤等待共用
    var categoryRow: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.categoryRow]
    }

    /// 對帳狀態選擇列，供點擊與標籤等待共用
    var reconciliationRow: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderEdit.reconciliationRow]
    }

    /// 依元素類型取得付款方式選擇列
    ///
    /// - Parameter type: 元素類型；既有點擊使用任意類型，標籤等待使用按鈕
    /// - Returns: 符合識別值與元素類型的付款方式列
    func paymentRow(matching type: XCUIElement.ElementType = .any) -> XCUIElement {
        app.descendants(matching: type)[BLAccessibilityID.OrderEdit.paymentRow]
    }

    /// 依指定方向尋找表單元素，位置簽章不再變動或達八次上限時停止
    ///
    /// - Parameters:
    ///   - element: 要捲進可點範圍的表單元素
    ///   - isSwipingUp: 是否向上滑動以尋找下方內容
    /// - Returns: 目標是否已連續兩次取得相同的有效框線且可點
    func waitForFormElement(_ element: XCUIElement, isSwipingUp: Bool) -> Bool {
        let container = rootElement
        guard container.waitForExistence(timeout: 5) else {
            return false
        }
        if element.snapshotFrame != nil, element.waitUntilStableAndHittable(timeout: 1) {
            return true
        }
        var previous = app.scrollPositionSignature(in: container)
        for _ in 0..<8 {
            if isSwipingUp {
                container.swipeUp()
            } else {
                container.swipeDown()
            }
            if element.waitUntilStableAndHittable(timeout: 1) {
                return true
            }
            let current = app.scrollPositionSignature(in: container)
            if let current, current == previous {
                return false
            }
            previous = current
        }
        return element.waitUntilStableAndHittable(timeout: 1)
    }

    /// 以短距離拖曳把表單元素捲到完整落在表單內，避免帶慣性的滑動讓元素衝到導覽列底下
    ///
    /// - Parameters:
    ///   - element: 要捲入表單可見範圍的元素
    ///   - isRevealingAbove: 目標在目前畫面上方時為真，內容往下拖；預設內容往上拖，找下方的目標
    ///   - isRequiringHittable: 是否要求目標可點；停用的列不保證回報可點時設為假
    /// - Returns: 目標是否完整落在表單範圍內，且符合可點要求
    /// - Note: 往上找到客戶欄露出就停止，頂端再往下拖會拉動表單 sheet
    func waitForFormElementGently(
        _ element: XCUIElement,
        isRevealingAbove: Bool = false,
        isRequiringHittable: Bool = true
    ) -> Bool {
        let container = rootElement
        guard container.waitForExistence(timeout: 5) else {
            return false
        }
        let startY: CGFloat = isRevealingAbove ? 0.25 : 0.45
        let endY: CGFloat = isRevealingAbove ? 0.45 : 0.25
        var previous = app.scrollPositionSignature(in: container)
        for _ in 0..<20 {
            if isFullyVisibleInForm(element, isRequiringHittable: isRequiringHittable) {
                return true
            }
            if isRevealingAbove, customerField.isHittableOnScreen {
                break
            }
            // 從左緣起拖，避開右側輸入欄
            let start = container.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: startY))
            let end = container.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: endY))
            start.press(forDuration: 0.1, thenDragTo: end)
            let current = app.scrollPositionSignature(in: container)
            if let current, current == previous {
                break
            }
            previous = current
        }
        return isFullyVisibleInForm(element, isRequiringHittable: isRequiringHittable)
    }

    /// 判斷表單元素的垂直範圍是否完整落在表單內，可選擇是否同時要求可點
    ///
    /// - Parameters:
    ///   - element: 要判斷的元素
    ///   - isRequiringHittable: 是否要求元素可點
    /// - Returns: 元素完整落在表單範圍內，且符合可點要求時為真
    func isFullyVisibleInForm(_ element: XCUIElement, isRequiringHittable: Bool = true) -> Bool {
        guard !isRequiringHittable || element.isHittableOnScreen,
              let frame = element.snapshotFrame,
              let formFrame = rootElement.snapshotFrame else {
            return false
        }
        return frame.minY >= formFrame.minY && frame.maxY <= formFrame.maxY
    }

    /// 點某個選擇器入口列開啟選擇器
    ///
    /// - Parameters:
    ///   - row: 要點擊的選項選擇列
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的選項選擇器
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    /// - Note: 表單已捲離頂端時，選擇列可能在畫面上方，先以慢速拖曳雙向尋找，再退回原本的捲動
    func tapPickerRow(
        _ row: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OptionPickerScreen {
        let isRevealed = row.isHittableOnScreen
            || (!customerField.isHittableOnScreen && revealInForm(row, isSearchingAboveFirst: true))
        if !isRevealed {
            try app.scrollToHittable(
                row,
                within: rootElement,
                file: file,
                line: line
            )
        }
        try row.tapAfterWaiting(in: app, file: file, line: line)
        let screen = OptionPickerScreen(app: app)
        try screen.requireReady(file: file, line: line)
        return screen
    }

    /// 以慢速拖曳雙向尋找表單元素，先找的方向由呼叫端決定，找不到再找另一個方向
    ///
    /// - Parameters:
    ///   - element: 要捲入表單可見範圍的元素
    ///   - isSearchingAboveFirst: 是否先往畫面上方找；上半部的選擇列為真，其餘預設先找下方
    ///   - isRequiringHittable: 是否要求目標可點；停用的列不保證回報可點時設為假
    /// - Returns: 目標是否完整落在表單範圍內，且符合可點要求
    func revealInForm(
        _ element: XCUIElement,
        isSearchingAboveFirst: Bool = false,
        isRequiringHittable: Bool = true
    ) -> Bool {
        waitForFormElementGently(
            element,
            isRevealingAbove: isSearchingAboveFirst,
            isRequiringHittable: isRequiringHittable
        )
            || waitForFormElementGently(
                element,
                isRevealingAbove: !isSearchingAboveFirst,
                isRequiringHittable: isRequiringHittable
            )
    }

    /// 以 identifier 前綴查詢第一個符合的元素，供以執行期名稱為鍵的列使用
    ///
    /// - Parameters:
    ///   - identifierPrefix: 列的 identifier 前綴，含費用名稱
    ///   - type: 要查詢的元素類型，預設為任意類型
    /// - Returns: identifier 以前綴開頭的第一個元素，不存在時元素的 `exists` 為 `false`
    func element(
        withIdentifierPrefix identifierPrefix: String,
        type: XCUIElement.ElementType = .any
    ) -> XCUIElement {
        app.descendants(matching: type)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", identifierPrefix))
            .firstMatch
    }

    /// 判斷表單元素上方的列是否已落在畫面內，元素在表單下半部或表單已捲到頂端時成立
    ///
    /// - Parameter element: 要判斷的元素
    /// - Returns: 元素中心位於表單中線以下，或客戶欄可點 (已在頂端) 時為真；框線不可用時為假
    func hasRowsAboveInView(_ element: XCUIElement) -> Bool {
        if customerField.isHittableOnScreen {
            return true
        }
        guard let frame = element.snapshotFrame,
              let formFrame = rootElement.snapshotFrame else {
            return false
        }
        return frame.midY >= formFrame.midY
    }
}
