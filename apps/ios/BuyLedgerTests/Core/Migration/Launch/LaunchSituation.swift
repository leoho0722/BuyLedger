//
//  LaunchSituation.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// 一種啟動的狀況與預期的下一步
struct LaunchSituation: CustomTestStringConvertible, Sendable {

    // MARK: - Properties

    /// 狀況的說明
    let testDescription: String

    /// 啟動時看到的狀況
    let conditions: LaunchConditions

    /// 預期的下一步
    let decision: LaunchDecision

    // MARK: - Init

    /// 依說明、狀況、結果的順序建立
    ///
    /// - Parameters:
    ///   - description: 狀況的說明
    ///   - conditions: 啟動時看到的狀況
    ///   - decision: 預期的下一步
    init(_ description: String, _ conditions: LaunchConditions, _ decision: LaunchDecision) {
        testDescription = description
        self.conditions = conditions
        self.decision = decision
    }
}

// MARK: - Nested Types

extension LaunchSituation {

    /// 停在阻擋畫面的一種出口
    struct Exit: CustomTestStringConvertible, Sendable {

        /// 出口的說明
        let testDescription: String

        /// 自動啟動時看到的狀況
        let conditions: LaunchConditions

        /// 預期的結果
        let decision: LaunchDecision

        /// 預期可以選的動作
        let resolutions: [LaunchResolution]

        /// 使用者重試時看到的狀況
        let retryConditions: LaunchConditions

        /// 重試時預期的下一步
        let retryDecision: LaunchDecision

        /// 依說明、狀況、結果、重試的順序建立
        ///
        /// - Parameters:
        ///   - description: 出口的說明
        ///   - conditions: 自動啟動時看到的狀況
        ///   - decision: 預期的結果
        ///   - resolutions: 預期可以選的動作
        ///   - retryConditions: 使用者重試時看到的狀況
        ///   - retryDecision: 重試時預期的下一步
        init(
            _ description: String,
            _ conditions: LaunchConditions,
            _ decision: LaunchDecision,
            resolutions: [LaunchResolution] = [.retry],
            retry retryConditions: LaunchConditions,
            _ retryDecision: LaunchDecision
        ) {
            testDescription = description
            self.conditions = conditions
            self.decision = decision
            self.resolutions = resolutions
            self.retryConditions = retryConditions
            self.retryDecision = retryDecision
        }
    }
}
