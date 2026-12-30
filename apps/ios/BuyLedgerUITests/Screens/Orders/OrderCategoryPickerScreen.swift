//
//  OrderCategoryPickerScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/10/18.
//

import XCTest

/// regular 版面類別選擇器 sheet 的 Page Object
@MainActor
struct OrderCategoryPickerScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Computed Properties

extension OrderCategoryPickerScreen {

    /// 類別選擇器的搜尋欄
    var pickerSearchField: XCUIElement {
        app.textFields[BLAccessibilityID.Orders.categoryPickerSearchField].firstMatch
    }

    /// regular 版面類別選擇器 sheet 的根元素
    var categoryPickerSheet: XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.Orders.categoryPickerSheet]
    }

    /// 類別選擇器搜尋欄的清除鈕是否存在，以判斷搜尋欄是否仍有文字
    var hasCategoryPickerSearchText: Bool {
        app.buttons[BLAccessibilityID.Orders.categoryPickerSearchClearButton].firstMatch.exists
    }

    /// 類別選擇器搜尋欄目前的輸入值，空欄時回傳空字串
    var categoryPickerSearchValue: String {
        let field = pickerSearchField
        return hasCategoryPickerSearchText ? (field.value as? String ?? "") : ""
    }
}

// MARK: - Internal Method

extension OrderCategoryPickerScreen {

    /// 點選類別選擇器內的類別格，必要時先露出格子再捲到可點位置
    ///
    /// - Parameters:
    ///   - name: 類別名稱
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapPickerCategory(
        _ name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let cell = categoryGrid.filterCategoryCell(name)
        try categoryGrid.revealFilterCategory(
            name,
            within: categoryPickerSheet,
            file: file,
            line: line
        )
        try categoryGrid.scrollToTappable(
            cell,
            within: categoryPickerSheet,
            maxDrags: 40,
            file: file,
            line: line
        )
        try cell.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 判斷類別選擇器內指定類別是否選中
    ///
    /// - Parameter name: 類別名稱
    /// - Returns: 格子是否存在且選中
    func isPickerCategorySelected(_ name: String) -> Bool {
        categoryGrid.filterCategoryCell(name).isSelected
    }

    /// 點類別選擇器內的組標題，切換展開；點前先捲到可點位置
    ///
    /// - Parameters:
    ///   - kindID: 組別種類的識別值
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapPickerGroupHeader(
        _ kindID: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let header = categoryGrid.filterGroupHeader(kindID)
        try categoryGrid.revealElement(
            header,
            within: categoryPickerSheet,
            file: file,
            line: line
        )
        try categoryGrid.scrollToTappable(
            header,
            within: categoryPickerSheet,
            maxDrags: 40,
            file: file,
            line: line
        )
        try header.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 讀取類別選擇器內組標題目前的展開值；讀取前先露出標題，露不出時讓測試失敗
    ///
    /// - Parameters:
    ///   - kindID: 組別種類的識別值
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 「已展開」或「已收合」；取不到時為 `nil`
    /// - Throws: 組標題未能露出時丟出測試錯誤
    func pickerGroupValue(
        _ kindID: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> String? {
        let header = categoryGrid.filterGroupHeader(kindID)
        try categoryGrid.revealElement(
            header,
            within: categoryPickerSheet,
            file: file,
            line: line
        )
        return header.value as? String
    }

    /// 在類別選擇器搜尋欄輸入文字
    ///
    /// - Parameters:
    ///   - text: 搜尋文字
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 搜尋欄點擊或鍵盤就緒失敗時丟出測試錯誤
    func typePickerSearch(
        _ text: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let field = pickerSearchField
        let clearID = BLAccessibilityID.Orders.categoryPickerSearchClearButton
        let clearButton = app.buttons[clearID].firstMatch
        try app.typeSearchText(
            text,
            into: field,
            clearButton: clearButton,
            file: file,
            line: line
        )
    }

    /// 點類別選擇器搜尋欄的清除鈕
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapPickerClearSearch(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let identifier = BLAccessibilityID.Orders.categoryPickerSearchClearButton
        try app.buttons[identifier].firstMatch.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 點類別選擇器的「完成」，套用暫存類別並關閉
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapPickerDone(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let identifier = BLAccessibilityID.Orders.categoryPickerDoneButton
        try app.buttons[identifier].firstMatch.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 點類別選擇器的「取消」，有變更時會呈現捨棄確認
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapPickerCancel(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let identifier = BLAccessibilityID.Orders.categoryPickerCancelButton
        try app.buttons[identifier].firstMatch.tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 下滑類別選擇器嘗試關閉，有未套用變更時應被擋下
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func expectCategoryPickerBlocksSwipeDismiss(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try app.expectSheetBlocksSwipeDismiss(categoryPickerSheet, file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension OrderCategoryPickerScreen: ScreenProtocol {

    /// 類別選擇器根元素的識別碼，取自 `BLAccessibilityID.Orders.categoryPickerSheet`
    var rootIdentifier: String {
        BLAccessibilityID.Orders.categoryPickerSheet
    }
}

// MARK: - Private Method

private extension OrderCategoryPickerScreen {

    /// 此畫面的類別格查詢與捲動互動
    var categoryGrid: CategoryGridInteraction {
        CategoryGridInteraction(app: app)
    }
}
