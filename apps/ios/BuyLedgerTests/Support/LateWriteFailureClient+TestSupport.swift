//
//  LateWriteFailureClient+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture

@testable import BuyLedger

extension LateWriteFailureClient {

    /// 沒有寫入失敗：訂閱後不送出任何值就結束
    static var noFailures: Self {
        Self(
            counts: {
                AsyncStream {
                    $0.finish()
                }
            }
        )
    }

    /// 讓不驗證寫入失敗通知的測試套用 `noFailures`
    ///
    /// - Parameter values: 要寫入替身的依賴集合
    /// - Note: 用法為 `.dependencies(LateWriteFailureClient.reportNoFailures)`
    static func reportNoFailures(_ values: inout DependencyValues) {
        values.lateWriteFailureClient = .noFailures
    }
}
