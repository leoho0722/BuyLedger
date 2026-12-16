//
//  TestErrors.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/27.
//

import Foundation

/// 測試共用的底層錯誤替身
enum TestErrors {}

// MARK: - Internal Method

extension TestErrors {

    /// 建立帶固定 `domain` 與 `code` 的底層錯誤替身
    ///
    /// - Parameter message: 要放入錯誤描述的文字
    /// - Returns: 可供持久化與網路測試使用的底層錯誤
    static func makeUnderlyingError(message: String) -> NSError {
        NSError(
            domain: "com.leoho.BuyLedger.tests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}
