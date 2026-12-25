//
//  UnsetOperation.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// 替身裡測試沒有指定的操作，被呼叫就回報問題讓測試失敗
struct UnsetOperation: Sendable {

    // MARK: - Properties

    /// 替身與操作的名稱，寫進問題說明，例如 `ExchangeRateService.fetchLatest`
    let name: String
}

// MARK: - Internal Method

extension UnsetOperation {

    /// 建立被呼叫就回報問題的 closure
    ///
    /// - Parameter placeholder: 回報問題之後交給呼叫端的值，讓流程走完而不是中斷整個測試行程
    /// - Returns: 可放進任何參數與錯誤型別的操作
    func returning<each Argument, Output: Sendable>(
        _ placeholder: Output
    ) -> @Sendable (repeat each Argument) -> Output {
        return { (argument: repeat each Argument) in
            reportCall(arguments: (repeat each argument))
            return placeholder
        }
    }

    /// 建立沒有回傳值、被呼叫就回報問題的 closure
    ///
    /// - Returns: 可放進任何參數與錯誤型別的操作
    func returningNothing<each Argument>() -> @Sendable (repeat each Argument) -> Void {
        return { (argument: repeat each Argument) in
            reportCall(arguments: (repeat each argument))
        }
    }

    /// 回報沒有指定的操作被呼叫，供 protocol 的替身使用
    ///
    /// - Parameter arguments: 呼叫端傳入的參數，寫進問題說明
    func reportCall(arguments: Any) {
        Issue.record("The test called \(name) without setting it. Arguments: \(arguments)")
    }
}
