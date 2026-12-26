//
//  XCUIApplication+ZhuyinInput.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/25.
//

import XCTest

// MARK: - Internal Method

/// 在系統的注音鍵盤逐鍵組字
@MainActor
extension XCUIApplication {

    /// 確認系統鍵盤有組出「小」需要的注音按鍵，沒有時略過測試
    ///
    /// - Throws: 缺少按鍵時丟出 `XCTSkip`
    func requireZhuyinKeys() throws {
        for symbol in zhuyinKeys {
            guard waitForKeyboardKey(symbol, timeout: 2) else {
                throw XCTSkip("系統鍵盤未提供注音按鍵「\(symbol)」，無法驗證逐鍵組字的外部環境差異")
            }
        }
    }

    /// 逐鍵輸入注音並點選候選字「小」
    ///
    /// - Parameters:
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 按鍵或候選字不存在或不可點時丟出 `UITestError.stopped`
    func composeZhuyinCandidate(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        for symbol in zhuyinKeys {
            try tapKeyboardKey(symbol, file: file, line: line)
        }
        try tapKeyboardCandidate("小", file: file, line: line)
    }
}

// MARK: - Private Method

@MainActor
private extension XCUIApplication {

    /// 以注音組成候選字「小」需要的軟體鍵盤按鍵
    var zhuyinKeys: [String] {
        ["ㄒ", "ㄧ", "ㄠ", "三聲、"]
    }
}
