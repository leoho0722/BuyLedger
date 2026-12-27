//
//  XCUIApplication+ChartQuery.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

import XCTest

// MARK: - Internal Method

/// 圖表朗讀內容的查詢
extension XCUIApplication {

    /// 等待朗讀文字與指定摘要完全相符的圖表出現在可及性樹上
    ///
    /// - Parameters:
    ///   - summary: 圖表的整體摘要
    ///   - timeout: 等待圖表出現的秒數
    /// - Returns: 是否在逾時前出現
    func hasChartSummary(_ summary: String, timeout: TimeInterval = 5) -> Bool {
        descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", summary))
            .firstMatch
            .waitForExistence(timeout: timeout)
    }

    /// 等待名稱與值都相符的圖表資料點出現在可及性樹上
    ///
    /// - Parameters:
    ///   - name: 資料點朗讀的名稱
    ///   - value: 資料點朗讀的值
    ///   - timeout: 等待資料點出現的秒數
    /// - Returns: 是否在逾時前出現
    func hasChartPoint(name: String, value: String, timeout: TimeInterval = 5) -> Bool {
        descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND value == %@", name, value))
            .firstMatch
            .waitForExistence(timeout: timeout)
    }
}
