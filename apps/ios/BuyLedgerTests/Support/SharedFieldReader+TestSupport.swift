//
//  SharedFieldReader+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

// MARK: - Computed Properties

extension SharedFieldReader {

    /// 讀不懂任何欄位時測試失敗的讀取器，給只看畫面值、不檢查紀錄的測試使用
    static var failingOnUnreadable: SharedFieldReader {
        SharedFieldReader(screenName: "測試", record: { Issue.record("\($0)") })
    }
}
