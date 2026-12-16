//
//  GoalProgressFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把月目標進度與目標金額組成總覽 hero 卡上的文字，例如「50% / $80,000」
struct GoalProgressFormatStyle {

    // MARK: - Properties

    /// 月目標金額，單位為新台幣；0 表示未設定
    private let goal: Decimal

    /// 目標金額呈現使用的地區設定
    private let locale: Locale

    // MARK: - Init

    /// 建立目標進度格式
    ///
    /// - Parameters:
    ///   - goal: 月目標金額，0 表示未設定
    ///   - locale: 用於呈現目標金額的地區設定
    init(goal: Decimal, locale: Locale) {
        self.goal = goal
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension GoalProgressFormatStyle: FormatStyle {

    /// 進度取整數百分比 (小數直接截斷)，後接 ` / ` 與目標金額
    ///
    /// - Parameter value: 目標進度 (0 ~ 1)
    /// - Returns: 例如「50% / $80,000」
    func format(_ value: CGFloat) -> String {
        "\(Int(value * 100))% / \(goal.formatted(.twd(locale: locale)))"
    }
}

// MARK: - Convenience

extension FormatStyle where Self == GoalProgressFormatStyle {

    /// 建立目標進度格式
    ///
    /// - Parameters:
    ///   - goal: 月目標金額，0 表示未設定
    ///   - locale: 用於呈現目標金額的地區設定
    /// - Returns: 使用指定目標金額與地區設定的目標進度格式
    static func goalProgress(goal: Decimal, locale: Locale) -> Self {
        Self(goal: goal, locale: locale)
    }
}
