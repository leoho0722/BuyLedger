//
//  BoundedPolling.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import Foundation

/// 以檢查次數為上限的等待，只用在沒有事件可以等的畫面更新與同步操作
///
/// CI 的虛擬機偶爾整台停住很久。以時鐘計算期限時，恢復後立刻過期，受測的工作還沒有機會執行；
/// 以次數計算時，停頓再久都只算一次
enum BoundedPolling {}

// MARK: - Internal Method

extension BoundedPolling {

    /// 等待條件成立，最多檢查 1,000 次，每次之間讓出執行緒 10 毫秒
    ///
    /// - Parameter condition: 要等的條件
    /// - Returns: 結束時條件是否成立
    /// - Throws: 等待期間被取消時丟出 `CancellationError`
    static func wait(until condition: () -> Bool) async throws -> Bool {
        for _ in 0..<1_000 {
            if condition() {
                return true
            }
            try await ContinuousClock().sleep(for: .milliseconds(10))
        }
        return condition()
    }

    /// 停住目前的執行緒等條件成立，最多檢查 3,000 次，每次之間停 10 毫秒
    ///
    /// 只給不能使用 `await` 的同步操作使用；測試的時間上限停不了被占住的執行緒，所以一定要有次數上限
    ///
    /// - Parameter condition: 要等的條件
    /// - Returns: 結束時條件是否成立
    static func blockThread(until condition: () -> Bool) -> Bool {
        for _ in 0..<3_000 {
            if condition() {
                return true
            }
            Thread.sleep(forTimeInterval: 0.01)
        }
        return condition()
    }
}
