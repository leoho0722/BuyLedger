//
//  DashboardGoal.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 總覽頁的月目標與達成進度，只在使用者設定了目標時存在
struct DashboardGoal: Equatable, Sendable {

    // MARK: - Properties

    /// 月目標金額，單位為新台幣；共用模組交出的字串讀不懂時為 `nil`
    let amount: Decimal?

    /// 已達月目標的比例 (0 ~ 1)，只用於進度條長度
    let progress: Double

    /// 已達月目標的整數百分比 (0 ~ 100)
    let percent: Int
}

// MARK: - Init

extension DashboardGoal {

    /// 由共用模組的月目標建立
    ///
    /// - Parameters:
    ///   - goal: 共用模組的月目標與進度
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(_ goal: SharedPresentation.dashboard.DashboardGoal, reader: SharedFieldReader) {
        self.init(
            amount: reader.decimal(goal.amount, field: "goal.amount"),
            progress: goal.progress,
            percent: Int(goal.percent)
        )
    }
}
