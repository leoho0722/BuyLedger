//
//  LedgerChangeClient+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture

@testable import BuyLedger

extension LedgerChangeClient {

    /// 帳本不會改變：變更序號固定為 0，訂閱後不送出任何值就結束
    static var unchanged: Self {
        Self(
            changes: {
                AsyncStream {
                    $0.finish()
                }
            },
            currentSequence: { 0 }
        )
    }

    /// 讓不驗證變更通知的測試套用 `unchanged`
    ///
    /// - Parameter values: 要寫入替身的依賴集合
    /// - Note: 用法為 `.dependencies(LedgerChangeClient.keepUnchanged)`
    static func keepUnchanged(_ values: inout DependencyValues) {
        values.ledgerChangeClient = .unchanged
    }
}
