//
//  MergeFlowScreen.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/7/24.
//

import XCTest

/// 訂單合併流程的 Page Object
@MainActor
struct MergeFlowScreen {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Internal Method

extension MergeFlowScreen {

    /// 等待指定訂單編號的候選列出現
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - timeout: 等待候選列出現的秒數
    /// - Returns: 候選列是否在逾時前出現
    func hasCandidate(orderID: String, timeout: TimeInterval = 5) -> Bool {
        candidateRow(orderID: orderID).waitForExistence(timeout: timeout)
    }

    /// 點指定訂單編號的候選列推進合併
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 已就緒的合併確認表單
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    @discardableResult
    func tapCandidate(
        orderID: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> OrderEditScreen {
        let row = candidateRow(orderID: orderID)
        try row.tapAfterWaiting(in: app, file: file, line: line)
        let screen = OrderEditScreen(app: app)
        try screen.requireReady(file: file, line: line)
        return screen
    }

    /// 點照片合計超過上限的候選列，推入挑選照片的步驟
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 候選列點不到，或挑選照片的步驟沒有出現時丟出測試錯誤
    func openPhotoStep(
        orderID: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try candidateRow(orderID: orderID).tapAfterWaiting(in: app, file: file, line: line)
        guard photoContinueButton.waitForExistence(timeout: 10) else {
            try app.stopWithDiagnostics("沒有推入挑選照片的步驟", file: file, line: line)
        }
    }

    /// 等待挑選照片的導覽列出現系統返回鍵
    ///
    /// - Parameter timeout: 等待返回鍵出現的秒數
    /// - Returns: 含繼續按鈕的導覽列是否有系統返回鍵；這一步是推入的畫面時才有
    func waitForPhotoStepBackButton(timeout: TimeInterval = 10) -> Bool {
        photoStepBackButton.waitForExistence(timeout: timeout)
    }

    /// 挑選照片的導覽列是否還有取消按鈕
    ///
    /// - Returns: 含繼續按鈕的導覽列有取消合併按鈕時為 `true`
    func hasCancelButtonInPhotoStep() -> Bool {
        photoStepNavigationBar.buttons[BLAccessibilityID.OrderMerge.cancelButton].exists
    }

    /// 點系統返回鍵，回到候選清單
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 返回鍵點不到，或候選清單沒有出現時丟出測試錯誤
    func tapBackToCandidates(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try photoStepBackButton.tapAfterWaiting(in: app, file: file, line: line)
        guard photoContinueButton.waitForNonExistence(timeout: 10) else {
            try app.stopWithDiagnostics("返回後仍在挑選照片的步驟", file: file, line: line)
        }
        try requireReady(file: file, line: line)
    }

    /// 切換一張照片是否保留
    ///
    /// - Parameters:
    ///   - index: 照片的位置，由 0 起算
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 照片點不到時丟出測試錯誤
    func togglePhoto(
        index: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try photoCell(index: index).tapAfterWaiting(in: app, file: file, line: line)
    }

    /// 等待一張照片變成保留或不保留
    ///
    /// - Parameters:
    ///   - index: 照片的位置，由 0 起算
    ///   - isKept: 預期是否保留
    ///   - timeout: 等待的秒數
    /// - Returns: 是否在逾時前變成預期的狀態
    func waitForPhoto(index: Int, isKept: Bool, timeout: TimeInterval = 5) -> Bool {
        let cell = photoCell(index: index)
        return Polling().wait(timeout: timeout) {
            cell.exists && cell.isSelected == isKept
        }
    }

    /// 點工具列的取消合併
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 支援的 UI 操作或等待失敗時丟出測試錯誤
    func tapCancel(file: StaticString = #filePath, line: UInt = #line) throws(UITestError) {
        let button = app.buttons[BLAccessibilityID.OrderMerge.cancelButton]
        try button.tapAfterWaiting(in: app, file: file, line: line)
    }
}

// MARK: - ScreenProtocol

extension MergeFlowScreen: ScreenProtocol {

    /// 合併候選 sheet 的根元素 identifier，即候選清單捲動容器
    var rootIdentifier: String {
        BLAccessibilityID.OrderMerge.candidateListRoot
    }
}

// MARK: - Private Method

private extension MergeFlowScreen {

    /// 挑選照片步驟的繼續按鈕
    var photoContinueButton: XCUIElement {
        app.buttons[BLAccessibilityID.OrderMerge.photoContinueButton]
    }

    /// 挑選照片步驟的導覽列
    var photoStepNavigationBar: XCUIElement {
        app.navigationBars
            .containing(.any, identifier: BLAccessibilityID.OrderMerge.photoContinueButton)
            .firstMatch
    }

    /// 挑選照片步驟的系統返回鍵
    var photoStepBackButton: XCUIElement {
        photoStepNavigationBar.buttons[SystemAccessibilityID.backButton]
    }

    /// 取指定位置的照片格
    ///
    /// - Parameter index: 照片的位置，由 0 起算
    /// - Returns: 對應的照片格
    func photoCell(index: Int) -> XCUIElement {
        app.buttons[BLAccessibilityID.OrderMerge.photoCell(index: index)]
    }

    /// 取指定訂單編號的候選列
    ///
    /// - Parameter orderID: 訂單編號
    /// - Returns: 對應的候選列元素
    func candidateRow(orderID: String) -> XCUIElement {
        app.descendants(matching: .any)[BLAccessibilityID.OrderMerge.candidateRow(orderID: orderID)]
    }
}
